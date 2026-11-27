"use strict";

const crypto = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");
const { sha256, stableJson } = require("../external-session-zero-adjudicator-v30");

const SCHEMA = "qicn.external-campaign.v1";
const TRUST_SCHEMA = "qicn.external-campaign-trust.v1";
const DRY_RUN = "internal_dry_run_not_external_evidence";
const EXTERNAL_CANDIDATE = "external_candidate_unverified";
const FILES = {
  freeze: ["design", "calibration", "schedule", "predictions"],
  acquisition: ["observations_sealed", "label_commitment", "acquisition_lineage"],
  score: ["blind_scores"],
  unblind: ["labels"],
  review: []
};
const DESIGN_V2 = "qicn.campaign-design.v2";
const FILES_V2 = {
  ...FILES,
  acquisition: [...FILES.acquisition, "operational_panel", "leak_audit"],
  score: [...FILES.score, "blind_receipt"]
};
const phaseFiles = design => design?.schema === DESIGN_V2 ? FILES_V2 : FILES;
const RECORD_TYPES = Object.keys(FILES);
const EVALUATOR_FILES = [
  "run-external-campaign-kit.js", "external-session-zero-adjudicator-v30.js",
  "external-session-zero-adjudicator-v31.js", "lib/external-campaign-kit.js", "lib/campaign-provenance.js",
  "lib/campaign-cn3.js", "lib/operational-measurements.js", "lib/independent-block-inference.js",
  "lib/gls-statistics.js", "lib/advanced-statistics.js", "lib/bridge-estimator-verification.js",
  "lib/campaign-v2-design.js", "lib/campaign-arx.js"
];

const isDigest = value => typeof value === "string" && /^[0-9a-f]{64}$/.test(value);

function evaluatorFingerprint() {
  return digestRecord(Object.fromEntries(EVALUATOR_FILES.map(file => [file,
    sha256(fs.readFileSync(path.join(__dirname, "..", file)))])));
}

function digestRecord(record) {
  return sha256(stableJson(record));
}

function signaturePayload(record) {
  const { signature_base64, ...unsigned } = record;
  return Buffer.from(stableJson(unsigned), "utf8");
}

function createRecord(fields, privateKey) {
  return {
    ...fields,
    signature_base64: crypto.sign(null, signaturePayload(fields), privateKey).toString("base64")
  };
}

function readJson(directory, name) {
  return JSON.parse(fs.readFileSync(path.join(directory, name), "utf8"));
}

function writeJson(directory, name, data) {
  fs.writeFileSync(path.join(directory, name), JSON.stringify(data, null, 2) + "\n", { flag: "wx" });
}

function keyFingerprint(pem) {
  const key = crypto.createPublicKey(pem);
  if (key.asymmetricKeyType !== "ed25519") throw new Error("Expected an Ed25519 trust key");
  return sha256(key.export({ type: "spki", format: "der" }));
}

function exactKeys(object, fields) {
  return !!object && typeof object === "object" && !Array.isArray(object)
    && Object.keys(object).length === fields.length && fields.every(field => Object.hasOwn(object, field));
}

function verifyRecords(directory, trust, phases) {
  const blockers = [];
  const artifacts = {};
  const artifactDigests = {};
  let previous = null;
  let previousTime = -Infinity;
  let campaignId;
  let origin;
  let reviewDecision;
  try {
    if (!exactKeys(trust, ["schema", "role_public_keys", "freeze_record_sha256"])
        || trust.schema !== TRUST_SCHEMA || !isDigest(trust.freeze_record_sha256)
        || !exactKeys(trust.role_public_keys, RECORD_TYPES)) {
      throw new Error("Require the out-of-band freeze anchor and five role keys");
    }
    const keys = trust.role_public_keys;
    const chronology = {};
    const keyHashes = RECORD_TYPES.map(role => keyFingerprint(keys[role]));
    if (new Set(keyHashes).size !== RECORD_TYPES.length) throw new Error("Role keys must be distinct");
    for (const type of phases) {
      const record = readJson(directory, type + ".record.json");
      const wantedKeys = ["schema", "type", "campaign_id", "origin", "previous_sha256", "issued_at",
        "artifacts", "signature_base64", ...(type === "review" ? ["decision", "rationale"] : [])];
      if (!exactKeys(record, wantedKeys) || record.schema !== SCHEMA || record.type !== type) {
        throw new Error("Malformed signed record: " + type);
      }
      const signature = Buffer.from(record.signature_base64, "base64");
      if (signature.length !== 64 || signature.toString("base64") !== record.signature_base64
          || !crypto.verify(null, signaturePayload(record), keys[type], signature)) {
        blockers.push(type === "review" ? "BLOCKED_HUMAN_VETO_SIGNATURE" : "BLOCKED_PREREGISTRATION_SIGNATURE");
      }
      const time = Date.parse(record.issued_at);
      if (!Number.isFinite(time) || new Date(time).toISOString() !== record.issued_at
          || time <= previousTime || record.previous_sha256 !== previous) {
        blockers.push("BLOCKED_BLINDING_QUARANTINE");
      }
      if (type === "freeze") {
        if (typeof record.campaign_id !== "string" || !record.campaign_id.trim()) throw new Error("Missing campaign ID");
        ({ campaign_id: campaignId, origin } = record);
        if (![DRY_RUN, EXTERNAL_CANDIDATE].includes(origin)) throw new Error("Unsupported campaign origin");
        if (digestRecord(record) !== trust.freeze_record_sha256) blockers.push("BLOCKED_PREREGISTRATION_FREEZE_ANCHOR");
      } else if (record.campaign_id !== campaignId || record.origin !== origin) {
        blockers.push("BLOCKED_BLINDING_QUARANTINE");
      }
      const files = phaseFiles(artifacts.design)[type];
      if (!exactKeys(record.artifacts, files)) throw new Error("Unexpected artifact slots: " + type);
      for (const file of files) {
        const bytes = fs.readFileSync(path.join(directory, file + ".json"));
        if (sha256(bytes) !== record.artifacts[file]) blockers.push("BLOCKED_PREREGISTRATION_SHA256");
        artifacts[file] = JSON.parse(bytes);
        artifactDigests[file] = record.artifacts[file];
      }
      if (type === "review") {
        reviewDecision = record.decision;
        if (!["authorize_protocol_review", "veto", "request_revision"].includes(reviewDecision)
            || typeof record.rationale !== "string" || !record.rationale.trim()) {
          throw new Error("Invalid review decision");
        }
        if (reviewDecision !== "authorize_protocol_review") blockers.push("BLOCKED_HUMAN_VETO");
      }
      previousTime = time;
      previous = digestRecord(record);
      chronology[type] = { signed_record_sha256: previous, time };
    }
    if (artifacts.design.evaluator_sha256 !== evaluatorFingerprint()) blockers.push("BLOCKED_EVALUATOR_FINGERPRINT");
    const sealed = artifacts.label_commitment;
    if (!exactKeys(sealed, ["label_sha256"]) || !isDigest(sealed.label_sha256)
        || (phases.includes("unblind") && (!isDigest(artifacts.labels.salt)
          || digestRecord(artifacts.labels) !== sealed.label_sha256))) {
      blockers.push("BLOCKED_BLINDING_QUARANTINE");
    }
    return { blockers: [...new Set(blockers)], artifacts, artifactDigests, campaignId, origin, reviewDecision, chronology,
      signed_chain_head_sha256: previous, role_key_fingerprints: keyHashes };
  } catch (error) {
    return { blockers: ["BLOCKED_CAMPAIGN_SCHEMA"], error: error.message };
  }
}

function verifyProvenance(directory, trust) {
  return verifyRecords(directory, trust, RECORD_TYPES);
}

function verifyBlindProvenance(directory, trust) {
  const forbidden = ["labels.json", "unblind.record.json", "review.record.json"];
  if (forbidden.some(file => fs.existsSync(path.join(directory, file)))) {
    return { blockers: ["BLOCKED_BLINDING_QUARANTINE"] };
  }
  return verifyRecords(directory, trust, ["freeze", "acquisition"]);
}

function blindReceipt(provenance, scores) {
  const { chronology, campaignId, artifactDigests } = provenance;
  return {
    schema: "qicn.blind-score-receipt.v2", campaign_id: campaignId,
    freeze_record_sha256: chronology.freeze.signed_record_sha256,
    acquisition_record_sha256: chronology.acquisition.signed_record_sha256,
    input_manifest_sha256: digestRecord(Object.fromEntries([...FILES_V2.freeze, ...FILES_V2.acquisition]
      .map(name => [name, artifactDigests[name]]))),
    scores_sha256: digestRecord(scores)
  };
}

function writePhaseRecord(directory, type, privateKey, fields, review, issuedAt = new Date().toISOString()) {
  const phaseIndex = RECORD_TYPES.indexOf(type);
  if (phaseIndex < 0) throw new Error("Unknown campaign phase");
  const key = privateKey instanceof crypto.KeyObject ? privateKey : crypto.createPrivateKey(privateKey);
  if (key.asymmetricKeyType !== "ed25519" || key.type !== "private") throw new Error("Expected an Ed25519 signing key");
  const previous = phaseIndex === 0 ? null : readJson(directory, RECORD_TYPES[phaseIndex - 1] + ".record.json");
  const context = previous ? { campaign_id: previous.campaign_id, origin: previous.origin } : fields;
  if (!exactKeys(context, ["campaign_id", "origin"]) || typeof context.campaign_id !== "string"
      || !context.campaign_id.trim() || ![DRY_RUN, EXTERNAL_CANDIDATE].includes(context.origin)) {
    throw new Error("A campaign ID and a recognized origin are required for the freeze");
  }
  if (type === "review" && (!exactKeys(review, ["decision", "rationale"])
      || !["authorize_protocol_review", "veto", "request_revision"].includes(review.decision)
      || typeof review.rationale !== "string" || !review.rationale.trim())) throw new Error("Review decision and rationale required");
  const files = phaseFiles(readJson(directory, "design.json"));
  const artifacts = Object.fromEntries(files[type].map(file => [
    file, sha256(fs.readFileSync(path.join(directory, file + ".json")))
  ]));
  const record = createRecord({ schema: SCHEMA, type, ...context, issued_at: issuedAt,
    previous_sha256: previous ? digestRecord(previous) : null, artifacts, ...(type === "review" ? review : {}) }, key);
  writeJson(directory, type + ".record.json", record);
  return digestRecord(record);
}

function signArtifactChain(directory, fields, keys, times, reviewDecision = "authorize_protocol_review") {
  let freezeAnchor;
  for (const type of RECORD_TYPES) {
    const anchor = writePhaseRecord(directory, type, keys[type], fields,
      { decision: reviewDecision, rationale: "Internal signature test vector" }, times[type]);
    if (type === "freeze") freezeAnchor = anchor;
  }
  return freezeAnchor;
}

module.exports = { SCHEMA, TRUST_SCHEMA, DRY_RUN, EXTERNAL_CANDIDATE, FILES, FILES_V2, DESIGN_V2, RECORD_TYPES,
  verifyProvenance, verifyBlindProvenance, writePhaseRecord, signArtifactChain,
  evaluatorFingerprint, isDigest, readJson, writeJson, exactKeys, digestRecord, blindReceipt };
