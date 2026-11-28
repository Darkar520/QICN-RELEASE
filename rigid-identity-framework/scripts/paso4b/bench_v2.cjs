"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { digestRecord, DRY_RUN, TRUST_SCHEMA: LEGACY_TRUST, verifyProvenance,
  RECORD_TYPES } = require("../lib/campaign-provenance");
const { evaluateCampaign } = require("../lib/external-campaign-kit");
const { analyze, Blocked, PENDING, readBytes, requireGate, saveJson, sha256 } = require("./common.cjs");
const { JOINT, STANDALONE, readChain } = require("./custody.cjs");
const { FLAGS, PHYSICAL_ARMS, forbidLabels, ingestOpaque, scoreArtifacts, openAssignment,
  validateSchedule } = require("./blind_bench.cjs");
const { validate } = require("./schema.cjs");

const MEMORY = "qicn_vs_strong_memory_rival";
const DISTINCTIVE = "INTERNAL_DRY_RUN_DISTINCTIVE_VS_MEMORY_RIVAL";
const INCONCLUSIVE = "INCONCLUSIVE_NO_DISTINCTIVE_ADVANTAGE_OVER_MEMORY_RIVAL";
const CONTRASTS = [
  ["erasure_drop", "erase", "sham"],
  ["transplant_gain", "erase", "transplant"],
  ["plasticity_off_erasure_drop", "erase_off", "sham_off"],
  ["sham_equivalence", "sham", "intact_reference"],
  ["off_target_equivalence", "off_target_switch", "sham"]
];

function fingerprintV2() {
  const sources = [
    "analysis.py", "common.cjs", "ingest.cjs", "schema.cjs", "blind_bench.cjs",
    "custody.cjs", "bench_v2.cjs", "memory_contract.cjs", "memory_rivals.py",
    "../v2/empirical_bernstein.py", "../v2/small_gain.py",
    "../../docs/protocols/paso4b-extension-v2.schema.json"
  ];
  return digestRecord(Object.fromEntries(sources.map(name =>
    [name, sha256(fs.readFileSync(path.join(__dirname, name), "utf8").replace(/\r\n/g, "\n"))])));
}

function certifyV2(model) {
  return { ...analyze("certify", model), ...FLAGS, schema: "qicn.paso4b.plant-cert.v2" };
}

function checkFreezeV2(bundle) {
  const { artifacts, mode, origin } = bundle;
  const names = ["calibration_4b_plan", "plant_uncertainty_cert", "eb_extension_config",
    "execution_order", "opaque_forecasts", "label_commitment", "memory_rival_fit"];
  const label = origin === DRY_RUN ? DRY_RUN : PENDING;
  for (const name of names) {
    validate(name, artifacts[name], 2);
    requireGate(artifacts[name].evidence_label === label, "BLOCKED_EVIDENCE_LABEL", name);
  }
  const { calibration_4b_plan: plan, plant_uncertainty_cert: cert, eb_extension_config: config,
    execution_order: order } = artifacts;
  requireGate(plan.specification.evidence_label === label && cert.model.evidence_label === label,
    "BLOCKED_EVIDENCE_LABEL");
  requireGate(config.mode === mode && plan.specification.mode === mode
    && config.evaluator_sha256 === fingerprintV2() && [JOINT, STANDALONE].includes(mode)
    && (mode === JOINT ? plan.n_frozen === 2048 && !!plan.specification.legacy : !plan.specification.legacy),
  "BLOCKED_EXTENSION_FROZEN_CONFIG");
  requireGate(config.sample_times_s[0] === 0
    && config.sample_times_s.every((time, i, times) => i === 0 || time > times[i - 1])
    && config.score_step < config.sample_times_s.length
    && [config.score_window, config.training_window, config.rival_validation_window].every(window =>
      window.every((index, i, indices) => index < config.sample_times_s.length
        && (i === 0 || index > indices[i - 1])))
    && config.training_window.every((index, i) => index === i)
    && Number.isFinite(config.nrmse_divisor) && config.nrmse_divisor > 0
    && [config.signal_channel, ...config.feature_channels].every(channel =>
      Number.isFinite(channel.upper - channel.lower) && channel.upper > channel.lower),
  "BLOCKED_EXTENSION_FROZEN_CONFIG");
  for (const [kind, dimensions] of [["input", "input_radius"], ["state", "state_radius"], ["output", "output_radius"]]) {
    const channels = config[kind + "_channels"];
    requireGate(channels.length === cert.model.domain[dimensions].length
      && new Set(channels.map(channel => channel.id)).size === channels.length, "BLOCKED_PHYSICAL_DIMENSIONS", kind);
  }
  requireGate(config.sensor_actuator_map.length === config.input_channels.length
    && new Set(config.sensor_actuator_map.map(x => x.actuator)).size === config.input_channels.length
    && config.sensor_actuator_map.every(row => config.input_channels.some(channel => channel.id === row.actuator)
      && config.output_channels.some(channel => channel.id === row.sensor))
    && cert.model.reset.sensor_indices.every(index => config.output_channels[index]?.unit === cert.model.reset.unit),
  "BLOCKED_PHYSICAL_UNITS");
  requireGate(digestRecord(certifyV2(cert.model)) === digestRecord(cert), "BLOCKED_PLANT_CERTIFICATE_REPLAY");
  requireGate(digestRecord(analyze("calibrate", plan.specification)) === digestRecord(plan), "BLOCKED_CALIBRATION_REPLAY");
  forbidLabels([order, artifacts.opaque_forecasts, artifacts.memory_rival_fit]);
  validateSchedule(order, plan.specification.reserve_manifest, mode);
}

function writeFreezeV2(directory, input, context) {
  const { model, specification, config, execution_order, opaque_forecasts, label_commitment,
    memory_rival_fit } = input;
  const artifacts = { eb_extension_config: { ...config, evaluator_sha256: fingerprintV2() },
    calibration_4b_plan: analyze("calibrate", specification), plant_uncertainty_cert: certifyV2(model),
    execution_order, opaque_forecasts, label_commitment, memory_rival_fit };
  checkFreezeV2({ ...context, artifacts });
  for (const [name, data] of Object.entries(artifacts)) saveJson(directory, name, data);
  return artifacts;
}

function fraction(value) {
  const [n, d = "1"] = String(value).split("/");
  return Number(n) / Number(d);
}

function deriveContrastInput(bundle, blocks) {
  const { calibration_4b_plan: plan, opaque_scores: scores, opaque_forecasts: forecasts } = bundle.artifacts;
  const predictionById = new Map(forecasts.rows.map(row => [row.id, row.predictions]));
  const scoreById = new Map(scores.rows.map(row => [row.id, row.losses]));
  const cap = fraction(plan.support[1]);
  const targetFor = {
    sham: "sham", erase: "sham", transplant: "transplant", sham_off: "sham_off",
    erase_off: "sham_off", off_target_switch: "sham", intact_reference: "sham"
  };
  const samples = blocks.map(block => {
    const byName = Object.fromEntries([...block.arms, block.intact_reference].map(arm => [arm.name, arm.id]));
    const byArm = Object.fromEntries(PHYSICAL_ARMS.map(name => {
      const score = scoreById.get(byName[name]);
      requireGate(score && Object.values(score).every(value => value <= cap),
        "BLOCKED_OUT_OF_FROZEN_SUPPORT", { block: block.id, arm: name });
      requireGate(digestRecord(predictionById.get(byName[name]).reference)
        === digestRecord(predictionById.get(byName[targetFor[name]]).qicn),
      "BLOCKED_FROZEN_COUNTERFACTUAL_TARGET", { block: block.id, arm: name });
      return [name, score];
    }));
    const mean = key => PHYSICAL_ARMS.reduce((total, name) => total + byArm[name][key], 0) / PHYSICAL_ARMS.length;
    return {
      ...Object.fromEntries(CONTRASTS.map(([key, left, right]) => [key, byArm[left].reference - byArm[right].reference])),
      [MEMORY]: Math.min(mean("m1"), mean("m2")) - mean("qicn")
    };
  });
  const input = { schema: "qicn.paso4b.contrasts.v2", ...FLAGS, evidence_label: plan.evidence_label,
    independence_record_sha256: bundle.digests.independence_record, planned_blocks: plan.n_frozen,
    block_ids: blocks.map(block => block.id), contrasts: [...CONTRASTS.map(([id]) => id), MEMORY].map(id => ({
      id, range: plan.support, alpha: plan.specification.allocations[id], deltas: samples.map(row => row[id])
    })) };
  validate("eb_contrasts_input", input, 2);
  return input;
}

function verifyLinkedLegacy(directory, trust, bundle, blocks) {
  if (bundle.mode === STANDALONE) return null;
  const legacyDirectory = path.join(directory, "legacy");
  const legacyTrust = { schema: LEGACY_TRUST, role_public_keys: trust.role_public_keys,
    freeze_record_sha256: trust.legacy_freeze_sha256 };
  const signed = verifyProvenance(legacyDirectory, legacyTrust);
  requireGate(signed.blockers.length === 0, signed.blockers[0], signed.error ?? signed.blockers);
  requireGate(signed.origin === bundle.origin && signed.campaignId === bundle.campaign_id
    && RECORD_TYPES.every(phase => signed.chronology[phase].signed_record_sha256
      === bundle.chronology[phase].legacy_record_sha256
      && signed.chronology[phase].time === bundle.chronology[phase].time), "BLOCKED_JOINT_CUSTODY_LINK");
  const designBytes = readBytes(legacyDirectory, "design");
  requireGate(sha256(designBytes) === signed.artifactDigests.design, "BLOCKED_PREREGISTRATION_SHA256", "design");
  const plan = bundle.artifacts.calibration_4b_plan;
  analyze("legacy_budget", { design_json: designBytes.toString("utf8"),
    legacy: plan.specification.legacy, n_frozen: plan.n_frozen });
  const labels = signed.artifacts.labels.blocks;
  requireGate(signed.artifacts.acquisition_lineage.acquisition_receipt_sha256
    === digestRecord(bundle.artifacts.bench_physical_telemetry)
    && labels.length === blocks.length && labels.every((label, i) => {
    const block = blocks[i];
    return label.id === block.id && label.donor_id === block.donor_id
      && label.arms.every(({ id, name }) => block.arms.some(row => row.id === id && row.name === name));
  }), "BLOCKED_JOINT_CUSTODY_LINK");
  const result = evaluateCampaign(legacyDirectory, legacyTrust);
  if (bundle.origin === DRY_RUN) requireGate(result.technical_pass === true
    && result.external_support_certified === false && result.external_holdout_used === false,
  "BLOCKED_LEGACY_TECHNICAL_GATES", result);
  return result;
}

function evaluateV2(directory, trust, rawBytes) {
  const bundle = readChain(directory, trust);
  const { artifacts, mode, origin } = bundle;
  const { calibration_4b_plan: plan, review_decision: review, opaque_scores: scores } = artifacts;
  checkFreezeV2(bundle);
  validate("review_decision", review, 2);
  requireGate(review.evidence_label === plan.evidence_label && review.decision === "authorize_protocol_review",
    "BLOCKED_HUMAN_VETO");
  forbidLabels(scores);
  validate("opaque_scores", scores, 2);
  requireGate(digestRecord(scoreArtifacts(bundle)) === digestRecord(scores), "BLOCKED_EXTENSION_SCORE_REPLAY");
  if (rawBytes !== undefined) {
    requireGate(sha256(rawBytes) === artifacts.bench_physical_telemetry.raw_sha256, "BLOCKED_RAW_ACQUISITION_SHA256");
    const replay = ingestOpaque(rawBytes, bundle, bundle.chronology.acquisition.time);
    requireGate(Object.entries(replay).every(([name, data]) => digestRecord(data) === digestRecord(artifacts[name])),
      "BLOCKED_PHYSICAL_INGESTION_REPLAY");
  }
  const blocks = openAssignment(bundle);
  const inputs = deriveContrastInput(bundle, blocks);
  const intervals = analyze("infer", { ...inputs, plan });
  const legacy = verifyLinkedLegacy(directory, trust, bundle, blocks);
  const { verifyMemoryContract } = require("./memory_contract.cjs");
  if (origin !== DRY_RUN) {
    let memory_rival_audit = { verdict: "MEMORY_CONTRACT_VERIFIED" };
    try {
      verifyMemoryContract(bundle);
    } catch (error) {
      if (!(error instanceof Blocked)) throw error;
      memory_rival_audit = { verdict: error.reason, detail: error.detail };
    }
    throw new Blocked("BLOCKED_EXTERNAL_HOLDOUT_ATTESTATION", { legacy, intervals, memory_rival_audit });
  }
  requireGate(intervals.off_target_equivalence.passed, "BLOCKED_OFF_TARGET_SWITCH_DETERIORATION", intervals);
  requireGate(intervals.sham_equivalence.passed, "BLOCKED_SHAM_EQUIVALENCE", intervals);
  requireGate(CONTRASTS.every(([id]) => intervals[id].passed), "INCONCLUSIVE_CONFIRMATORY_CONTRASTS", intervals);
  // The deterministic replay rejects unqualified rivals before using the comparative result.
  verifyMemoryContract(bundle);
  const distinctive = intervals[MEMORY].passed;
  const interval = intervals[MEMORY].interval;
  const margin = fraction(plan.specification.decision_margins[MEMORY]);
  const memoryDiagnostic = distinctive ? "MEMORY_RIVAL_MARGIN_EXCEEDED"
    : interval.upper_bernstein < margin ? "RIVAL_MATCHES_OR_EXCEEDS_QICN" : "MEMORY_RIVAL_ADVANTAGE_UNRESOLVED";
  const receipt = { schema: "qicn.paso4b.receipt.v2", ...FLAGS, evidence_label: plan.evidence_label,
    mode, verdict: distinctive ? DISTINCTIVE : INCONCLUSIVE, memory_diagnostic: memoryDiagnostic,
    n_frozen: plan.n_frozen, legacy, intervals, signed_chain_head_sha256: bundle.signed_chain_head_sha256,
    extension_evaluator_sha256: artifacts.eb_extension_config.evaluator_sha256,
    independence_record_sha256: bundle.digests.independence_record, contrasts_sha256: digestRecord(inputs) };
  validate("eb_extension_receipt", receipt, 2);
  return { receipt, inputs };
}

module.exports = { MEMORY, DISTINCTIVE, INCONCLUSIVE, CONTRASTS, certifyV2, fingerprintV2,
  checkFreezeV2, writeFreezeV2, deriveContrastInput, evaluateV2 };
