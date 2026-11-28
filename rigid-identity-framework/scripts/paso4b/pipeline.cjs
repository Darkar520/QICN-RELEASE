"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { verifyProvenance, digestRecord, DRY_RUN } = require("../lib/campaign-provenance");
const { alphaAllocation } = require("../lib/campaign-v2-design");
const { ARMS, PULSE_ARMS, finiteUnit } = require("../lib/campaign-cn3");
const { evaluateCampaign } = require("../lib/external-campaign-kit");
const { SCHEMA, PENDING, FREEZE, ACQUISITION, PREFIX, Blocked, requireGate, sha256,
  saveJson, boundFiles, analyze, freshOutput, command } = require("./common.cjs");
const { OFF_TARGET, auditTelemetry, ingest } = require("./ingest.cjs");

const DEFINITIONS = [
  ["erasure_drop", "erase", "sham"],
  ["transplant_gain", "erase", "transplant"],
  ["plasticity_off_erasure_drop", "erase_off", "sham_off"],
  ["sham_equivalence", "sham", "intact_reference"],
  ["off_target_equivalence", OFF_TARGET, "sham"]
];

function fingerprint() {
  const names = ["analysis.py", "common.cjs", "ingest.cjs", "pipeline.cjs", "prepare.cjs", "schema.cjs",
    "../v2/empirical_bernstein.py", "../v2/small_gain.py",
    "../../docs/protocols/paso4b-extension-v1.schema.json"];
  return digestRecord(Object.fromEntries(names.map(name => {
    const source = fs.readFileSync(path.join(__dirname, name), "utf8").replace(/\r\n/g, "\n");
    return [name, sha256(source)];
  })));
}

function checkFreeze(plan, cert, config, design, origin) {
  const { validate } = require("./schema.cjs");
  validate("calibration_4b_plan", plan);
  validate("plant_uncertainty_cert", cert);
  const label = origin === DRY_RUN ? DRY_RUN : PENDING;
  const usableChannel = channel => typeof channel?.unit === "string" && !!channel.unit
    && Number.isFinite(channel.lower) && Number.isFinite(channel.upper) && channel.lower < channel.upper;
  const telemetryBounds = ["relay_load_max", "relay_load_delta", "pickup", "drift", "noise",
    "recovery", "saturation"];
  requireGate([plan, cert, config, plan.specification, cert.model].every(value => value.evidence_label === label),
    "BLOCKED_EVIDENCE_LABEL");
  requireGate(config.schema === SCHEMA && config.evaluator_sha256 === fingerprint()
    && config.external_support_certified === false && config.score_step === design.time_series.score_step
    && config.sample_times_s.length === design.time_series.time_points
    && config.sample_times_s[0] === 0 && config.sample_times_s
      .every((time, i, times) => Number.isFinite(time) && (i === 0 || time > times[i - 1]))
    && config.feature_channels.length === design.channels.feature_length
    && usableChannel(config.signal_channel) && config.feature_channels.every(usableChannel)
    && telemetryBounds.every(field => Number.isFinite(config.telemetry_limits[field])
      && config.telemetry_limits[field] >= 0)
    && config.input_channels.length === cert.model.domain.input_radius.length
    && config.state_channels.length === cert.model.domain.state_radius.length
    && config.output_channels.length === cert.model.domain.output_radius.length
    && config.sensor_actuator_map.length === config.input_channels.length
    && config.sensor_actuator_map.every(entry => config.input_channels.some(channel => channel.id === entry.actuator)
      && config.output_channels.some(channel => channel.id === entry.sensor))
    && config.input_channels.every(entry => entry.unit && entry.id)
    && config.output_channels.every(entry => entry.unit && entry.id)
    && config.state_channels.every(entry => entry.unit && entry.id)
    && Number.isFinite(config.phase_reference_rad)
    && Number.isFinite(config.nrmse_divisor) && config.nrmse_divisor > 0,
  "BLOCKED_EXTENSION_FROZEN_CONFIG");
  const legacy = plan.specification.legacy;
  requireGate(Number(legacy.alpha) === design.alpha && Number(legacy.pulse_alpha) === alphaAllocation(design).pulse
    && Number(legacy.pulse_equivalence) === design.pulse.negative_equivalence_margin
    && plan.n_frozen === design.cn3.independent_blocks, "BLOCKED_JOINT_FAMILY_CONTRACT");
  const reserve = plan.specification.reserve_manifest;
  requireGate(Object.keys(config.off_target_schedule).length === reserve.length
    && reserve.every(({ id }) => typeof config.off_target_schedule[id]?.id === "string"
      && finiteUnit(config.off_target_schedule[id].frozen_prediction)),
  "BLOCKED_OFF_TARGET_SCHEDULE");
  requireGate(digestRecord(analyze("certify", cert.model)) === digestRecord(cert),
    "BLOCKED_PLANT_CERTIFICATE_REPLAY");
  requireGate(digestRecord(analyze("calibrate", plan.specification)) === digestRecord(plan),
    "BLOCKED_CALIBRATION_REPLAY");
}

function deriveContrasts(bundle, acquisition, independentDigest, plan, config) {
  const { validate } = require("./schema.cjs");
  const { independence_record: independence, bench_physical_telemetry: telemetry } = acquisition;
  const { labels, blind_scores: blindScores } = bundle.artifacts;
  const expected = plan.specification.reserve_manifest;
  const cap = Math.max(...plan.support.map(x => {
    const [numerator, denominator = 1] = String(x).split("/");
    return Number(numerator) / Number(denominator);
  }));
  const score = new Map(blindScores.map(arm => [arm.id, arm]));
  requireGate([telemetry.blocks, independence.blocks, labels.blocks].every(rows => rows.length === plan.n_frozen)
    && score.size === blindScores.length, "BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER");
  requireGate(telemetry.evidence_label === plan.evidence_label && independence.evidence_label === plan.evidence_label
    && telemetry.external_support_certified === false && independence.external_support_certified === false
    && independence.basis === (bundle.origin === DRY_RUN ? "separate_deterministic_simulator_streams"
      : "prospective_independence_requires_external_documentation"), "BLOCKED_INDEPENDENCE_RECORD");

  let previous = bundle.chronology.freeze.time;
  const allIds = new Set([...score.keys()]);
  const seen = Object.fromEntries(["id", "preparation_sha256", "content_sha256", "donor_id"].map(key => [
    key, new Set(["id", "preparation_sha256", "content_sha256"].includes(key)
      ? [plan.specification.instrument_pilot, plan.specification.effect_pilot, plan.specification.support_audit]
        .flatMap(group => group.map(row => row[key])) : [])
  ]));
  const rows = expected.map(({ id, preparation_sha256 }, i) => {
    const label = labels.blocks[i];
    const physical = telemetry.blocks[i];
    const independent = independence.blocks[i];
    const commitment = Object.fromEntries(["id", "donor_id", "preparation_sha256",
      "content_sha256", "acquired_at"].map(key => [key, physical[key]]));
    requireGate(id === label.id && id === physical.id && preparation_sha256 === physical.preparation_sha256
      && label.donor_id === physical.donor_id && digestRecord(independent) === digestRecord(commitment),
    "BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER", id);
    for (const [key, found] of Object.entries(seen)) {
      requireGate(typeof physical[key] === "string" && !!physical[key] && !found.has(physical[key]),
        "BLOCKED_CIRCULAR_PILOT_LEAKAGE", { id, key });
      found.add(physical[key]);
    }
    const time = Date.parse(physical.acquired_at);
    requireGate(time > previous && time < bundle.chronology.acquisition.time
      && new Date(time).toISOString() === physical.acquired_at, "BLOCKED_ACQUISITION_CHRONOLOGY", id);
    previous = time;
    requireGate(physical.arms.length === ARMS.length + PULSE_ARMS.length + 1
      && [...ARMS, ...PULSE_ARMS, OFF_TARGET].every(name => physical.arms.some(x => x.name === name)),
    "BLOCKED_PHYSICAL_ARM_SET", id);
    const named = Object.fromEntries(label.arms.map(arm => {
      requireGate(physical.arms.some(x => x.id === arm.id && x.name === arm.name) && allIds.delete(arm.id),
        "BLOCKED_ACQUISITION_LABEL_MATCH", id);
      return [arm.name, score.get(arm.id)];
    }));
    const off = config.off_target_schedule[id];
    requireGate(physical.off_target_observation.id === off.id
      && physical.arms.some(x => x.id === off.id && x.name === OFF_TARGET)
      && !score.has(off.id), "BLOCKED_OFF_TARGET_SCHEDULE", id);
    const measurements = {
      ...named, [OFF_TARGET]: physical.off_target_observation, intact_reference: physical.intact_reference.observation
    };
    const predictions = {
      sham: named.sham.fitted_prediction, erase: named.sham.fitted_prediction,
      transplant: named.transplant.fitted_prediction, sham_off: named.sham_off.fitted_prediction,
      erase_off: named.sham_off.fitted_prediction, [OFF_TARGET]: off.frozen_prediction,
      intact_reference: named.sham.fitted_prediction
    };
    requireGate(off.frozen_prediction === named.sham.fitted_prediction, "BLOCKED_OFF_TARGET_SCHEDULE", id);
    const losses = Object.fromEntries(Object.entries(predictions).map(([name, target]) => {
      const observation = measurements[name];
      requireGate(finiteUnit(target) && finiteUnit(observation.z_op)
        && observation.z_op === observation.serial_observations[config.score_step],
      "BLOCKED_PHYSICAL_RANGE", { id, arm: name });
      const value = Math.abs(observation.z_op - target) / config.nrmse_divisor;
      requireGate(value <= cap, "BLOCKED_OUT_OF_FROZEN_SUPPORT", { id, arm: name });
      return [name, value];
    }));
    return losses;
  });
  requireGate(allIds.size === 0, "BLOCKED_ACQUISITION_LABEL_MATCH");
  const payload = { schema: "qicn.paso4b.contrasts.v1", evidence_label: plan.evidence_label,
    external_support_certified: false, independence_record_sha256: independentDigest,
    block_ids: expected.map(row => row.id), planned_blocks: plan.n_frozen,
    contrasts: DEFINITIONS.map(([id, left, right]) => ({
      id, range: plan.support, alpha: plan.specification.allocations[id],
      deltas: rows.map(losses => losses[left] - losses[right])
    })) };
  validate("eb_contrasts_input", payload);
  return payload;
}

function checkIntervals(intervals) {
  requireGate(intervals.off_target_equivalence.passed, "BLOCKED_OFF_TARGET_SWITCH_DETERIORATION", intervals);
  requireGate(intervals.sham_equivalence.passed, "BLOCKED_SHAM_EQUIVALENCE", intervals);
  requireGate(Object.values(intervals).every(row => row.passed), "INCONCLUSIVE_CONFIRMATORY_CONTRASTS", intervals);
}

function evaluate(directory, trust, rawBytes) {
  const { validate } = require("./schema.cjs");
  const signed = verifyProvenance(directory, trust);
  requireGate(signed.blockers.length === 0, signed.blockers[0], signed.error ?? signed.blockers);
  const { calibration, acquisition_lineage: lineage, design, schedule } = signed.artifacts;
  requireGate(calibration.source_id.startsWith(PREFIX), "BLOCKED_EXTENSION_FREEZE_SHA256");
  const freezeDigest = calibration.source_id.slice(PREFIX.length);
  const acquisitionDigest = lineage.acquisition_receipt_sha256;
  const { documents: frozen } = boundFiles(directory, "freeze", freezeDigest, FREEZE);
  const { documents: acquired, digests } = boundFiles(directory, "acquisition", acquisitionDigest, ACQUISITION);
  const { calibration_4b_plan: plan, plant_uncertainty_cert: cert, eb_extension_config: config } = frozen;
  validate("bench_physical_telemetry", acquired.bench_physical_telemetry);
  validate("independence_record", acquired.independence_record);
  checkFreeze(plan, cert, config, design, signed.origin);
  auditTelemetry(acquired.bench_physical_telemetry.blocks, config, cert.model);
  const independenceDigest = digests.independence_record;
  if (rawBytes !== undefined) {
    requireGate(sha256(rawBytes) === acquired.bench_physical_telemetry.raw_sha256,
      "BLOCKED_RAW_ACQUISITION_SHA256");
    const replay = ingest(rawBytes, design, schedule, plan, config, cert.model, {
      freeze: new Date(signed.chronology.freeze.time).toISOString(),
      acquisition: new Date(signed.chronology.acquisition.time).toISOString()
    });
    const wanted = { observations_sealed: signed.artifacts.observations_sealed, ...acquired };
    requireGate(digestRecord(replay) === digestRecord(wanted), "BLOCKED_PHYSICAL_INGESTION_REPLAY");
  }
  const inputs = deriveContrasts(signed, acquired, independenceDigest, plan, config);
  const intervals = analyze("infer", { ...inputs, plan });
  const legacy = evaluateCampaign(directory, trust);
  if (signed.origin !== DRY_RUN) {
    throw new Blocked("BLOCKED_EXTERNAL_HOLDOUT_ATTESTATION", { legacy, intervals });
  }
  checkIntervals(intervals);
  requireGate(legacy.technical_pass === true && legacy.external_support_certified === false
    && signed.signed_chain_head_sha256 === legacy.signed_chain_head_sha256,
  "BLOCKED_LEGACY_TECHNICAL_GATES", legacy);
  const receipt = { schema: "qicn.paso4b.receipt.v1", verdict: "INTERNAL_DRY_RUN_ONLY",
    evidence_label: DRY_RUN, external_holdout_used: false, external_support_certified: false,
    legacy, intervals, signed_chain_head_sha256: signed.signed_chain_head_sha256,
    legacy_evaluator_sha256: design.evaluator_sha256, extension_evaluator_sha256: config.evaluator_sha256,
    freeze_manifest_sha256: freezeDigest, acquisition_manifest_sha256: acquisitionDigest,
    independence_record_sha256: independenceDigest, contrasts_sha256: digestRecord(inputs), n_frozen: plan.n_frozen };
  validate("eb_extension_receipt", receipt);
  return { receipt, inputs };
}

if (require.main === module) {
  command(() => {
    const [operation, directory, trustPath, output, rawPath, acquisitionAt] = process.argv.slice(2);
    const trust = JSON.parse(fs.readFileSync(trustPath, "utf8"));
    if (operation === "evaluate") {
      const { receipt, inputs } = evaluate(directory, trust, rawPath ? fs.readFileSync(rawPath) : undefined);
      const dest = freshOutput(output);
      saveJson(dest, "eb_contrasts_input", inputs);
      saveJson(dest, "eb_extension_receipt", receipt);
      return { verdict: receipt.verdict, n_frozen: receipt.n_frozen, external_support_certified: false };
    }
    requireGate(operation === "ingest_bench_run", "BLOCKED_UNKNOWN_COMMAND");
    const { verifyFreeze } = require("./prepare.cjs");
    const { origin, freeze, design, schedule, plan, cert, config } = verifyFreeze(directory, trust);
    checkFreeze(plan, cert, config, design, origin);
    const data = ingest(fs.readFileSync(rawPath), design, schedule, plan, config, cert.model,
      { freeze, acquisition: acquisitionAt });
    const dest = freshOutput(output);
    for (const [name, body] of Object.entries(data)) saveJson(dest, name, body);
    const digest = require("./common.cjs").createManifest(dest, "acquisition", ACQUISITION);
    return { status: "INGESTED_PENDING_ACQUISITION_SIGNATURE", acquisition_receipt_sha256: digest,
      n_frozen: plan.n_frozen, evidence_label: plan.evidence_label, external_support_certified: false };
  });
}

module.exports = { fingerprint, checkFreeze, deriveContrasts, checkIntervals, evaluate };
