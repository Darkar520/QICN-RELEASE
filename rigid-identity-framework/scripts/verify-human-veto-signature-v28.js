#!/usr/bin/env node
/*
 * v28 verifies Ed25519 records against a trusted registry, an independently
 * supplied report digest, and a recorded replay set. The self-test uses ISO
 * timestamps as local test vectors. This does not verify a TSA signature.
 */
const fs = require("node:fs");
const path = require("node:path");
const os = require("node:os");
const crypto = require("node:crypto");
const { stableJson, publicKeyFingerprint } = require("./verify-human-veto-signature-v27");

const ROOT = path.resolve(__dirname, "..");
const PRODUCTION_REGISTRY = path.join(ROOT, "docs", "fixtures", "TRUSTED_KEYS_REGISTRY_v27.json");
const BOUNDARY = { external_support_certified: false, external_holdout_used: false, human_review_signed: false };
const TIMESTAMP_TOLERANCE_SECONDS = 300;
const SHA256 = /^[a-f0-9]{64}$/;

function canonicalRecordPayload(record) {
  const { signature_base64, ...payload } = record;
  return Buffer.from(stableJson(payload));
}

function timestampMillis(value) {
  if (typeof value !== "string") return null;
  const parts = value.match(/^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})(?:\.(\d{1,3}))?Z$/);
  if (!parts) return null;
  const canonical = parts[1] + "." + (parts[2] ?? "").padEnd(3, "0") + "Z";
  const millis = Date.parse(canonical);
  return Number.isFinite(millis) && new Date(millis).toISOString() === canonical ? millis : null;
}

function validateTimestampToken(record) {
  const token = record.timestamp_token_rfc3161;
  const signedAt = record.signed_at;
  if (!token || typeof token !== "string") return { ok: false, reason: "MISSING_TIMESTAMP_TOKEN" };
  if (!signedAt || typeof signedAt !== "string") return { ok: false, reason: "MISSING_SIGNED_AT" };
  const tokenMs = timestampMillis(token);
  const signedMs = timestampMillis(signedAt);
  if (tokenMs === null) return { ok: false, reason: "MALFORMED_TIMESTAMP_TOKEN" };
  if (signedMs === null) return { ok: false, reason: "MALFORMED_SIGNED_AT" };
  const delta = Math.abs(tokenMs - signedMs) / 1000;
  if (delta > TIMESTAMP_TOLERANCE_SECONDS) {
    return { ok: false, reason: "TIMESTAMP_TOKEN_OUTSIDE_TOLERANCE", delta_seconds: delta };
  }
  return { ok: true, delta_seconds: delta };
}

function isDigest(value) {
  return typeof value === "string" && SHA256.test(value);
}

function validateReportBinding(record, expectedReportSha256) {
  const reportSha = record.report_sha256;
  if (!isDigest(reportSha)) return { ok: false, reason: "MISSING_OR_INVALID_REPORT_SHA256" };
  if (!isDigest(expectedReportSha256)) return { ok: false, reason: "MISSING_OR_INVALID_EXPECTED_REPORT_SHA256" };
  if (reportSha !== expectedReportSha256) return { ok: false, reason: "REPORT_SHA256_MISMATCH" };
  return { ok: true, report_sha256: reportSha };
}

function readRegistry(registryPath) {
  return JSON.parse(fs.readFileSync(registryPath, "utf8"));
}

function isReplay(registry, record) {
  return (registry.used_replay_protection_entries ?? []).some((entry) =>
    isDigest(entry?.report_sha256) && timestampMillis(entry.timestamp_token_rfc3161) !== null
    && entry.report_sha256 === record.report_sha256 && entry.timestamp_token_rfc3161 === record.timestamp_token_rfc3161);
}

function verifySignedRecord(record, registryPath = PRODUCTION_REGISTRY, options = {}) {
  const strict = options.strict !== false;
  let fingerprint;
  let publicKey;
  try {
    if (typeof record?.public_key_pem === "string") {
      publicKey = crypto.createPublicKey(record.public_key_pem);
      if (publicKey.asymmetricKeyType === "ed25519") fingerprint = publicKeyFingerprint(record.public_key_pem);
    }
  } catch {
    // An invalid supplied key is a rejected record, not a verifier failure.
  }
  if (!fingerprint) return { ok: false, reason: "INVALID_PUBLIC_KEY", trusted: false, key_fingerprint_sha256: null };
  const registry = readRegistry(registryPath);
  const trusted = (registry.trusted_keys ?? []).some((entry) =>
    entry?.status === "active"
    && (entry.scope === "human_review" || (options.allowSelfTestScope === true && entry.scope === "self_test_only"))
    && entry.reviewer_id === record.reviewer_id
    && entry.key_fingerprint_sha256 === fingerprint && entry.public_key_pem === record.public_key_pem);
  const result = (ok, reason) => ({ ok, reason, trusted, key_fingerprint_sha256: fingerprint });
  if (!trusted) return result(false, "UNTRUSTED_PUBLIC_KEY");
  const signature = Buffer.from(record.signature_base64 || "", "base64");
  if (!crypto.verify(null, canonicalRecordPayload(record), publicKey, signature)) {
    return result(false, "SIGNATURE_INVALID");
  }

  if (strict) {
    const timestamp = validateTimestampToken(record);
    if (!timestamp.ok) return result(false, timestamp.reason);
    const binding = validateReportBinding(record, options.expectedReportSha256);
    if (!binding.ok) return result(false, binding.reason);
    if (isReplay(registry, record)) return result(false, "REPLAY_DETECTED");
  }

  return result(true, strict ? "signature_verified_with_trusted_registry_key_plus_replay_protection"
    : "signature_verified_with_trusted_registry_key_legacy");
}

function isActiveHumanReviewer(entry) {
  if (!entry || entry.scope !== "human_review" || entry.status !== "active"
      || entry.reviewer_type !== "human" || typeof entry.reviewer_id !== "string"
      || entry.reviewer_id.trim() === "" || !entry.artifact_hashes
      || typeof entry.artifact_hashes !== "object" || Array.isArray(entry.artifact_hashes)) return false;
  const hashes = Object.values(entry.artifact_hashes);
  if (hashes.length === 0 || !hashes.every(isDigest)) return false;
  try {
    return crypto.createPublicKey(entry.public_key_pem).asymmetricKeyType === "ed25519"
      && publicKeyFingerprint(entry.public_key_pem) === entry.key_fingerprint_sha256;
  } catch {
    return false;
  }
}

function checkGovernance(registryPath = PRODUCTION_REGISTRY) {
  const eligible = (readRegistry(registryPath).trusted_keys ?? []).filter(isActiveHumanReviewer);
  return {
    verdict: eligible.length ? "REGISTERED_HUMAN_REVIEWER_AVAILABLE" : "BLOCKED_NO_REGISTERED_HUMAN_REVIEWER",
    registered_human_reviewers: eligible.length,
    ...BOUNDARY
  };
}

function writeJson(file, value) {
  fs.writeFileSync(file, JSON.stringify(value, null, 2) + "\n", "utf8");
}

function buildSelfTest(dir) {
  function makeReviewer(id) {
    const keys = crypto.generateKeyPairSync("ed25519");
    const pem = keys.publicKey.export({ type: "spki", format: "pem" });
    return { id, pem, privateKey: keys.privateKey };
  }
  const registered = makeReviewer("v28-registered-self-test-only");
  const unregistered = makeReviewer("v28-unregistered-self-test-only");
  const registryPath = path.join(dir, "registry.json");
  const registry = {
    trusted_keys: [{
      reviewer_id: registered.id,
      key_fingerprint_sha256: publicKeyFingerprint(registered.pem),
      public_key_pem: registered.pem,
      status: "active",
      scope: "self_test_only"
    }],
    used_replay_protection_entries: []
  };
  writeJson(registryPath, registry);

  function makeArtifact(name, content) {
    const file = path.join(dir, name);
    fs.writeFileSync(file, content, "utf8");
    return crypto.createHash("sha256").update(fs.readFileSync(file)).digest("hex");
  }
  const expectedReportSha256 = makeArtifact("target.txt", "target report fixture");
  const otherReportSha256 = makeArtifact("other.txt", "other report fixture");
  const timestamp = "2026-05-27T00:00:00Z";
  const expected = "signature_verified_with_trusted_registry_key_plus_replay_protection";
  const test = (record) => verifySignedRecord(record, registryPath, { expectedReportSha256, allowSelfTestScope: true });

  function sign(reviewer, overrides = {}) {
    const record = {
      schema_version: "3.0.0",
      reviewer_id: reviewer.id,
      decision: "approve_test_vector_only",
      signed_at: timestamp,
      timestamp_token_rfc3161: timestamp,
      report_sha256: expectedReportSha256,
      public_key_pem: reviewer.pem,
      test_vector_not_human_review: true
    };
    for (const [key, value] of Object.entries(overrides)) {
      if (value === undefined) delete record[key];
      else record[key] = value;
    }
    record.signature_base64 = crypto.sign(null, canonicalRecordPayload(record), reviewer.privateKey).toString("base64");
    return record;
  }

  const valid = sign(registered);
  const registeredResult = test(valid);
  const mutatedSignature = Buffer.from(valid.signature_base64, "base64");
  mutatedSignature[0] ^= 1;
  const negative = [
    ["unregistered_key_rejection", sign(unregistered), "UNTRUSTED_PUBLIC_KEY"],
    ["altered_signature_rejection", { ...valid, signature_base64: mutatedSignature.toString("base64") }, "SIGNATURE_INVALID"],
    ["wrong_artifact_rejection", sign(registered, { report_sha256: otherReportSha256 }), "REPORT_SHA256_MISMATCH"],
    ["missing_timestamp_rejection", sign(registered, { timestamp_token_rfc3161: undefined }), "MISSING_TIMESTAMP_TOKEN"],
    ["outside_timestamp_rejection", sign(registered, { timestamp_token_rfc3161: "2026-05-27T00:05:01Z" }), "TIMESTAMP_TOKEN_OUTSIDE_TOLERANCE"],
    ["missing_report_sha256_rejection", sign(registered, { report_sha256: undefined }), "MISSING_OR_INVALID_REPORT_SHA256"],
    ["invalid_report_sha256_rejection", sign(registered, { report_sha256: "z".repeat(64) }), "MISSING_OR_INVALID_REPORT_SHA256"]
  ];
  const checks = {};
  let passed = registeredResult.ok && registeredResult.reason === expected;
  for (const [name, record, reason] of negative) {
    checks[name] = test(record);
    if (checks[name].ok || checks[name].reason !== reason) passed = false;
  }

  registry.used_replay_protection_entries.push({
    report_sha256: valid.report_sha256,
    timestamp_token_rfc3161: valid.timestamp_token_rfc3161
  });
  writeJson(registryPath, registry);
  const replay = test(valid);
  return {
    schema_version: "3.0.0",
    strict_mode: true,
    immutable_registry: true,
    temp_registry_scope: "ephemeral_self_test_only",
    registered_key_verification: registeredResult,
    ...checks,
    replay_attack_rejection: replay,
    result: passed && !replay.ok && replay.reason === "REPLAY_DETECTED" ? "PASS" : "FAIL",
    ...BOUNDARY
  };
}

function selfTest(out) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "qicn-veto-v28-"));
  try {
    const report = buildSelfTest(dir);
    const reportPath = path.join(dir, "report.json");
    writeJson(reportPath, report);
    if (out) fs.copyFileSync(reportPath, out);
    return report;
  } finally {
    fs.rmSync(dir, { recursive: true });
  }
}

function main(args) {
  const selfTestMode = args.includes("--self-test");
  const mode = selfTestMode ? "--self-test" : "--check-governance";
  const prefix = selfTestMode ? "--out=" : "--registry=";
  const positional = args.filter((arg) => arg !== mode);
  if (args.length - positional.length > 1 || positional.length > 1
      || (positional.length && (!positional[0].startsWith(prefix) || positional[0].length === prefix.length))) {
    console.error("Usage: node scripts/verify-human-veto-signature-v28.js --self-test [--out=<file>] | --check-governance [--registry=<file>]");
    return 1;
  }
  const explicitPath = positional[0]?.slice(prefix.length);
  if (!selfTestMode) {
    const report = checkGovernance(explicitPath);
    console.log(JSON.stringify(report));
    return report.registered_human_reviewers ? 0 : 2;
  }

  const report = selfTest(explicitPath);
  console.log("Human veto signature self-test v28: " + report.result
    + "; registered=" + report.registered_key_verification.ok
    + "; unregistered_rejected=" + !report.unregistered_key_rejection.ok
    + "; replay_rejected=" + !report.replay_attack_rejection.ok + "; immutable_registry=true");
  return report.result === "PASS" ? 0 : 1;
}

if (require.main === module) {
  try {
    process.exitCode = main(process.argv.slice(2));
  } catch (error) {
    if (error.code !== "ENOENT") throw error;
    console.error("Registry file not found.");
    process.exitCode = 1;
  }
}

module.exports = { verifySignedRecord, publicKeyFingerprint, selfTest, stableJson, validateTimestampToken, validateReportBinding, checkGovernance };
