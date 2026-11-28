"use strict";

const crypto = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");
const { stableJson } = require("../external-session-zero-adjudicator-v30");
const { DRY_RUN, EXTERNAL_CANDIDATE, RECORD_TYPES, exactKeys, isDigest, digestRecord } =
  require("../lib/campaign-provenance");
const { requireGate, loadJson, saveJson, readBytes, fileDigest, sha256 } = require("./common.cjs");

const RECORD_SCHEMA = "qicn.paso4b.phase.v2";
const TRUST_SCHEMA = "qicn.paso4b.trust.v2";
const JOINT = "joint_with_legacy_kit";
const STANDALONE = "eb_standalone_physical_bench";
const PHASE_FILES = {
  freeze: ["eb_extension_config", "calibration_4b_plan", "plant_uncertainty_cert",
    "execution_order", "opaque_forecasts", "label_commitment", "memory_rival_fit"],
  acquisition: ["bench_physical_telemetry", "independence_record"],
  score: ["opaque_scores"],
  unblind: ["opened_assignment"],
  review: ["review_decision"]
};
const SCORER_FILES = {
  freeze: ["eb_extension_config", "execution_order", "opaque_forecasts"],
  acquisition: PHASE_FILES.acquisition
};

const recordName = stage => stage + ".record";
const utc = value => typeof value === "string" && Number.isFinite(Date.parse(value))
  && new Date(value).toISOString() === value;

function signatureData(record) {
  const { signature_base64, ...unsigned } = record;
  return Buffer.from(stableJson(unsigned), "utf8");
}

function signStage(directory, stage, key, context, issuedAt) {
  const index = RECORD_TYPES.indexOf(stage);
  requireGate(index >= 0 && utc(issuedAt), "BLOCKED_EXTENSION_PHASE_CONTEXT");
  const prior = index ? loadJson(directory, recordName(RECORD_TYPES[index - 1])) : null;
  const { campaign_id, origin, mode } = prior ?? context;
  const legacy = context.legacy_record_sha256 ?? null;
  requireGate(typeof campaign_id === "string" && !!campaign_id.trim()
    && [DRY_RUN, EXTERNAL_CANDIDATE].includes(origin)
    && ((mode === JOINT && isDigest(legacy)) || (mode === STANDALONE && legacy === null)),
  "BLOCKED_EXTENSION_PHASE_CONTEXT");
  requireGate(key?.asymmetricKeyType === "ed25519" && key.type === "private", "BLOCKED_CUSTODIAN_KEYS");
  const body = {
    schema: RECORD_SCHEMA, type: stage, campaign_id, origin, mode, issued_at: issuedAt,
    previous_sha256: prior ? digestRecord(prior) : null, legacy_record_sha256: legacy,
    artifacts: Object.fromEntries(PHASE_FILES[stage].map(name => [name, fileDigest(directory, name)]))
  };
  const record = { ...body, signature_base64: crypto.sign(null, signatureData(body), key).toString("base64") };
  saveJson(directory, recordName(stage), record);
  return digestRecord(record);
}

function publicKeys(trust) {
  requireGate(exactKeys(trust, ["schema", "role_public_keys", "freeze_record_sha256", "legacy_freeze_sha256"])
    && trust.schema === TRUST_SCHEMA && exactKeys(trust.role_public_keys, RECORD_TYPES)
    && isDigest(trust.freeze_record_sha256), "BLOCKED_PREREGISTRATION_FREEZE_ANCHOR");
  let keys;
  try {
    keys = Object.fromEntries(RECORD_TYPES.map(role => [role, crypto.createPublicKey(trust.role_public_keys[role])]));
  } catch (error) {
    requireGate(false, "BLOCKED_CUSTODIAN_KEYS", error.message);
  }
  const values = Object.values(keys);
  requireGate(values.every(key => key.asymmetricKeyType === "ed25519")
    && new Set(values.map(key => sha256(key.export({ type: "spki", format: "der" })))).size === values.length,
  "BLOCKED_CUSTODIAN_KEYS");
  return keys;
}

function readChain(directory, trust, through = "review", blind = false) {
  const keys = publicKeys(trust);
  const end = RECORD_TYPES.indexOf(through);
  requireGate(end >= 0 && (!blind || through === "acquisition"), "BLOCKED_EXTENSION_PHASE_CONTEXT");
  const artifacts = {};
  const texts = {};
  const digests = {};
  const chronology = {};
  let context;
  let previous = null;
  let previousTime = -Infinity;
  for (const stage of RECORD_TYPES.slice(0, end + 1)) {
    const record = loadJson(directory, recordName(stage));
    requireGate(exactKeys(record, ["schema", "type", "issued_at", "campaign_id", "origin", "mode",
      "previous_sha256", "legacy_record_sha256", "artifacts", "signature_base64"])
      && record.schema === RECORD_SCHEMA && record.type === stage
      && exactKeys(record.artifacts, PHASE_FILES[stage]), "BLOCKED_EXTENSION_PHASE_SCHEMA", stage);
    const signature = Buffer.from(record.signature_base64, "base64");
    requireGate(signature.length === 64 && signature.toString("base64") === record.signature_base64
      && crypto.verify(null, signatureData(record), keys[stage], signature), "BLOCKED_PREREGISTRATION_SIGNATURE", stage);
    const time = Date.parse(record.issued_at);
    requireGate(utc(record.issued_at) && time > previousTime && record.previous_sha256 === previous,
      "BLOCKED_BLINDING_QUARANTINE", stage);
    const { campaign_id, mode, origin, legacy_record_sha256 } = record;
    const anchor = digestRecord(record);
    if (stage === "freeze") {
      requireGate(anchor === trust.freeze_record_sha256 && typeof campaign_id === "string" && !!campaign_id.trim()
        && [DRY_RUN, EXTERNAL_CANDIDATE].includes(origin)
        && ((mode === JOINT && isDigest(legacy_record_sha256) && legacy_record_sha256 === trust.legacy_freeze_sha256)
          || (mode === STANDALONE && legacy_record_sha256 === null && trust.legacy_freeze_sha256 === null)),
      "BLOCKED_PREREGISTRATION_FREEZE_ANCHOR");
      context = { campaign_id, mode, origin };
    } else {
      requireGate(campaign_id === context.campaign_id && mode === context.mode && origin === context.origin
        && (mode === JOINT ? isDigest(legacy_record_sha256) : legacy_record_sha256 === null),
      "BLOCKED_BLINDING_QUARANTINE", stage);
    }
    for (const name of (blind ? SCORER_FILES : PHASE_FILES)[stage]) {
      const bytes = readBytes(directory, name);
      const digest = sha256(bytes);
      requireGate(digest === record.artifacts[name], "BLOCKED_EXTENSION_" + stage.toUpperCase() + "_SHA256", name);
      texts[name] = bytes.toString("utf8");
      artifacts[name] = JSON.parse(texts[name]);
      digests[name] = digest;
    }
    chronology[stage] = { time, signed_record_sha256: anchor, legacy_record_sha256 };
    previous = anchor;
    previousTime = time;
  }
  return { ...context, chronology, digests, texts, artifacts, signed_chain_head_sha256: previous };
}

function blindView(directory, output) {
  // The destination receives an allowlist. Even extra scratch files stay with their original custodian.
  fs.mkdirSync(output);
  for (const phase of ["freeze", "acquisition"]) {
    for (const name of [...SCORER_FILES[phase], recordName(phase)]) {
      fs.copyFileSync(path.join(directory, name + ".json"), path.join(output, name + ".json"));
    }
  }
}

function requireBlindView(directory) {
  const wanted = ["freeze", "acquisition"].flatMap(phase =>
    [...SCORER_FILES[phase], recordName(phase)].map(name => name + ".json"));
  requireGate(fs.readdirSync(directory).length === wanted.length
    && wanted.every(name => fs.lstatSync(path.join(directory, name)).isFile()), "BLOCKED_BLINDING_QUARANTINE");
}

module.exports = { RECORD_SCHEMA, TRUST_SCHEMA, JOINT, STANDALONE, PHASE_FILES, utc,
  signStage, readChain, blindView, requireBlindView };
