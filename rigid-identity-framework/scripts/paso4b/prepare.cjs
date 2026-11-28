"use strict";

const crypto = require("node:crypto");
const fs = require("node:fs");
const { stableJson } = require("../external-session-zero-adjudicator-v30");
const { SCHEMA, TRUST_SCHEMA, RECORD_TYPES, FILES_V2, DESIGN_V2, DRY_RUN, EXTERNAL_CANDIDATE,
  digestRecord, isDigest, exactKeys, evaluatorFingerprint } = require("../lib/campaign-provenance");
const { FREEZE, PREFIX, requireGate, sha256, loadJson, readBytes, saveJson, analyze,
  boundFiles, createManifest, freshOutput, command } = require("./common.cjs");
const { checkFreeze, fingerprint } = require("./pipeline.cjs");

function prepareFreeze(directory, input, origin) {
  const { model, specification, config, design, calibration, schedule, predictions } = input;
  const cert = analyze("certify", model);
  const plan = analyze("calibrate", specification);
  const frozenConfig = { ...config, evaluator_sha256: fingerprint() };
  checkFreeze(plan, cert, frozenConfig, design, origin);
  saveJson(directory, "calibration_4b_plan", plan);
  saveJson(directory, "plant_uncertainty_cert", cert);
  saveJson(directory, "eb_extension_config", frozenConfig);
  const digest = createManifest(directory, "freeze", FREEZE);
  const source_id = PREFIX + digest;
  const rivals = Object.fromEntries(Object.entries(calibration.rivals)
    .map(([id, fit]) => [id, { ...fit, fit_source_id: source_id }]));
  for (const [name, value] of Object.entries({
    design, calibration: { ...calibration, source_id, rivals }, schedule, predictions
  })) saveJson(directory, name, value);
  return { source_id, plan, cert, config: frozenConfig };
}

function verifyFreeze(directory, trust) {
  const phase = loadJson(directory, "freeze.record");
  requireGate(exactKeys(trust, ["schema", "role_public_keys", "freeze_record_sha256"])
    && trust.schema === TRUST_SCHEMA && exactKeys(trust.role_public_keys, RECORD_TYPES)
    && isDigest(trust.freeze_record_sha256) && digestRecord(phase) === trust.freeze_record_sha256,
  "BLOCKED_PREREGISTRATION_FREEZE_ANCHOR");
  const keys = Object.fromEntries(RECORD_TYPES.map(role => {
    const key = crypto.createPublicKey(trust.role_public_keys[role]);
    requireGate(key.asymmetricKeyType === "ed25519", "BLOCKED_CUSTODIAN_KEYS");
    return [role, key];
  }));
  requireGate(new Set(Object.values(keys).map(key => sha256(key.export({ type: "spki", format: "der" })))).size
    === RECORD_TYPES.length, "BLOCKED_CUSTODIAN_KEYS");
  requireGate(exactKeys(phase, ["schema", "type", "campaign_id", "origin", "issued_at",
    "previous_sha256", "artifacts", "signature_base64"])
    && phase.schema === SCHEMA && phase.type === "freeze" && phase.previous_sha256 === null
    && typeof phase.campaign_id === "string" && !!phase.campaign_id.trim()
    && [DRY_RUN, EXTERNAL_CANDIDATE].includes(phase.origin) && Number.isFinite(Date.parse(phase.issued_at))
    && new Date(phase.issued_at).toISOString() === phase.issued_at, "BLOCKED_PREREGISTRATION_FREEZE_ANCHOR");
  const { signature_base64, ...unsigned } = phase;
  const signature = Buffer.from(signature_base64, "base64");
  requireGate(signature.length === 64 && signature.toString("base64") === signature_base64
    && crypto.verify(null, Buffer.from(stableJson(unsigned)), keys.freeze, signature),
  "BLOCKED_PREREGISTRATION_SIGNATURE");
  requireGate(exactKeys(phase.artifacts, FILES_V2.freeze), "BLOCKED_CAMPAIGN_SCHEMA");
  const frozen = Object.fromEntries(FILES_V2.freeze.map(name => {
    const bytes = readBytes(directory, name);
    requireGate(sha256(bytes) === phase.artifacts[name], "BLOCKED_PREREGISTRATION_SHA256", name);
    return [name, JSON.parse(bytes)];
  }));
  requireGate(frozen.design.schema === DESIGN_V2 && frozen.design.evaluator_sha256 === evaluatorFingerprint()
    && frozen.design.evidence_label === phase.origin, "BLOCKED_EVALUATOR_FINGERPRINT");
  const source = frozen.calibration.source_id;
  requireGate(typeof source === "string" && source.startsWith(PREFIX), "BLOCKED_EXTENSION_FREEZE_SHA256");
  const { documents: { calibration_4b_plan: plan, plant_uncertainty_cert: cert, eb_extension_config: config } } =
    boundFiles(directory, "freeze", source.slice(PREFIX.length), FREEZE);
  return { ...frozen, origin: phase.origin, freeze: phase.issued_at, plan, cert, config };
}

if (require.main === module) {
  command(() => {
    const [inputPath, output] = process.argv.slice(2);
    const input = JSON.parse(fs.readFileSync(inputPath, "utf8"));
    const directory = freshOutput(output);
    const { source_id, plan } = prepareFreeze(directory, input, input.design.evidence_label);
    return { status: "READY_FOR_FREEZE_SIGNATURE", source_id, n_frozen: plan.n_frozen,
      evidence_label: plan.evidence_label, external_support_certified: false };
  });
}

module.exports = { prepareFreeze, verifyFreeze };
