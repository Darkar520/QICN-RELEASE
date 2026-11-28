"use strict";

const { ARMS, PULSE_ARMS, finiteUnit } = require("../lib/campaign-cn3");
const { digestRecord, exactKeys, isDigest, DRY_RUN } = require("../lib/campaign-provenance");
const { OFF_TARGET, REFERENCE, auditTelemetry, deriveArm } = require("./ingest.cjs");
const { JOINT, utc, readChain, requireBlindView } = require("./custody.cjs");
const { requireGate, sha256 } = require("./common.cjs");

const FLAGS = { external_holdout_used: false, external_support_certified: false };
const PHYSICAL_ARMS = [...ARMS, OFF_TARGET, REFERENCE];
const NAME_SET = new Set([...PHYSICAL_ARMS, ...PULSE_ARMS]);
const PREDICTIONS = ["reference", "qicn", "m1", "m2"];
const identity = row => ({ id: row.id, preparation_sha256: row.preparation_sha256,
  content_sha256: row.content_sha256, donor_id: row.donor_id });
const opaque = value => typeof value === "string" && /^[0-9a-f]{32}$/.test(value);

function forbidLabels(value) {
  const scan = entry => {
    if (typeof entry === "string") {
      const tokens = entry.toLowerCase().split(/[^a-z0-9_]+/u);
      requireGate(!tokens.some(token => NAME_SET.has(token)), "BLOCKED_ACQUISITION_LABEL_LEAK");
    } else if (Array.isArray(entry)) {
      for (const child of entry) scan(child);
    } else if (entry && typeof entry === "object") {
      for (const [key, child] of Object.entries(entry)) {
        scan(key);
        scan(child);
      }
    }
  };
  scan(value);
}

function namesFor(mode) {
  return mode === JOINT ? [...PHYSICAL_ARMS, ...PULSE_ARMS] : PHYSICAL_ARMS;
}

function validateSchedule(order, reserve, mode) {
  requireGate(order.blocks.length === reserve.length && order.blocks.length >= 2,
    "BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER");
  const seen = new Set();
  for (const [index, row] of order.blocks.entries()) {
    requireGate(exactKeys(row, ["id", "arm_ids"]) && row.id === reserve[index].id
      && row.arm_ids.length === namesFor(mode).length
      && row.arm_ids.every(id => opaque(id) && !seen.has(id) && seen.add(id)),
    "BLOCKED_FROZEN_ARM_SCHEDULE", row.id);
  }
  return seen;
}

function auditChronology(order, blocks, freeze, acquisition, sampleTimes) {
  let previous = freeze;
  requireGate(Number.isFinite(freeze) && Number.isFinite(acquisition) && freeze < acquisition
    && order.blocks.length === blocks.length, "BLOCKED_INTRA_BLOCK_ORDER_OR_ARM_TIME");
  for (const [i, planned] of order.blocks.entries()) {
    const block = blocks[i];
    requireGate(block.id === planned.id && block.arms.length === planned.arm_ids.length,
      "BLOCKED_INTRA_BLOCK_ORDER_OR_ARM_TIME", block.id);
    for (const [j, arm] of block.arms.entries()) {
      requireGate(arm.id === planned.arm_ids[j] && utc(arm.started_at) && utc(arm.ended_at),
        "BLOCKED_INTRA_BLOCK_ORDER_OR_ARM_TIME", arm.id);
      const start = Date.parse(arm.started_at);
      const end = Date.parse(arm.ended_at);
      requireGate(previous < start && start < end && end < acquisition
        && (end - start) / 1000 >= sampleTimes.at(-1), "BLOCKED_INTRA_BLOCK_ORDER_OR_ARM_TIME", arm.id);
      previous = end;
    }
  }
}

function checkLineage(plan, blocks, mode) {
  const source = plan.specification;
  const pilots = ["instrument_pilot", "effect_pilot", "support_audit", "training_manifest", "rival_validation_manifest"]
    .flatMap(key => source[key] ?? []);
  const seen = Object.fromEntries(["id", "preparation_sha256", "content_sha256", "donor_id"]
    .map(key => [key, new Set(pilots.map(row => row[key]).filter(Boolean))]));
  const expected = source.reserve_manifest;
  requireGate(expected.length === blocks.length && plan.n_frozen === blocks.length,
    "BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER");
  for (const [i, block] of blocks.entries()) {
    requireGate(block.id === expected[i].id && block.preparation_sha256 === expected[i].preparation_sha256
      && block.arms.length === namesFor(mode).length, "BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER");
    for (const [key, found] of Object.entries(seen)) {
      const value = block[key];
      requireGate(typeof value === "string" && !!value && !found.has(value)
        && (key.endsWith("_sha256") ? isDigest(value) : true), "BLOCKED_CIRCULAR_PILOT_LEAKAGE", { id: block.id, key });
      found.add(value);
    }
    requireGate(block.donor_id !== block.id, "BLOCKED_INDEPENDENCE_RECORD");
  }
}

function ingestOpaque(rawBytes, bundle, acquisition) {
  const { calibration_4b_plan: plan, eb_extension_config: config, execution_order: order } = bundle.artifacts;
  const raw = JSON.parse(rawBytes);
  forbidLabels(raw);
  requireGate(raw.schema === "qicn.paso4b.raw-bench.v2" && raw.evidence_label === plan.evidence_label
    && raw.external_support_certified === false && raw.external_holdout_used === false && Array.isArray(raw.blocks),
  "BLOCKED_PHYSICAL_RAW_SCHEMA");
  validateSchedule(order, plan.specification.reserve_manifest, bundle.mode);
  auditChronology(order, raw.blocks, bundle.chronology.freeze.time, acquisition, config.sample_times_s);
  const blocks = raw.blocks.map(row => {
    requireGate(exactKeys(row, ["id", "preparation_sha256", "donor_id", "arms"]), "BLOCKED_PHYSICAL_RAW_SCHEMA");
    const arms = row.arms.map(arm => {
      requireGate(exactKeys(arm, ["id", "started_at", "ended_at", "time_s", "signal", "features", "telemetry"]),
        "BLOCKED_PHYSICAL_RAW_SCHEMA", arm.id);
      const { id, started_at, ended_at, telemetry } = arm;
      return { id, started_at, ended_at, telemetry, observation: deriveArm(arm, config) };
    });
    const traces = arms.map(({ observation: { f, serial_observations }, telemetry }) =>
      digestRecord({ f, serial_observations, telemetry })).sort();
    const record = { id: row.id, preparation_sha256: row.preparation_sha256,
      donor_id: row.donor_id, content_sha256: digestRecord(traces) };
    return { ...record, arms };
  });
  checkLineage(plan, blocks, bundle.mode);
  const evidence_label = plan.evidence_label;
  return {
    bench_physical_telemetry: { schema: "qicn.paso4b.telemetry.v2", ...FLAGS,
      evidence_label, raw_sha256: sha256(rawBytes), blocks },
    independence_record: { schema: "qicn.paso4b.independence.v2", ...FLAGS, evidence_label,
      basis: bundle.origin === DRY_RUN ? "separate_simulator_units" : "external_review_required",
      blocks: blocks.map(identity) }
  };
}

function scoreArtifacts(bundle) {
  const { opaque_forecasts: forecasts, bench_physical_telemetry: telemetry, execution_order: order,
    calibration_4b_plan: plan, eb_extension_config: config, independence_record: independence } = bundle.artifacts;
  const { validate } = require("./schema.cjs");
  forbidLabels([telemetry, forecasts, order, independence, config]);
  validate("opaque_forecasts", forecasts, 2);
  validate("bench_physical_telemetry", telemetry, 2);
  validate("independence_record", independence, 2);
  validate("execution_order", order, 2);
  const ids = validateSchedule(order, plan?.specification.reserve_manifest ?? order.blocks, bundle.mode);
  const forecastMap = new Map(forecasts.rows.map(row => [row.id, row.predictions]));
  requireGate(ids.size === forecastMap.size && forecasts.rows.length === forecastMap.size
    && [...ids].every(id => forecastMap.has(id)), "BLOCKED_FROZEN_ARM_SCHEDULE");
  auditChronology(order, telemetry.blocks, bundle.chronology.freeze.time,
    bundle.chronology.acquisition.time, config.sample_times_s);
  if (plan) checkLineage(plan, telemetry.blocks, bundle.mode);
  const label = config.evidence_label;
  requireGate(digestRecord(telemetry.blocks.map(identity)) === digestRecord(independence.blocks)
    && telemetry.evidence_label === label && independence.evidence_label === label
    && independence.basis === (bundle.origin === DRY_RUN ? "separate_simulator_units" : "external_review_required"),
  "BLOCKED_INDEPENDENCE_RECORD");
  const { score_window: window, nrmse_divisor: divisor } = config;
  const rows = telemetry.blocks.flatMap(block => block.arms.map(arm => {
    const { f, z_op, serial_observations } = arm.observation;
    const predictions = forecastMap.get(arm.id);
    requireGate(arm.id === arm.observation.id && serial_observations.length === config.sample_times_s.length
      && f.length === config.feature_channels.length && z_op === serial_observations[config.score_step]
      && exactKeys(predictions, PREDICTIONS), "BLOCKED_PHYSICAL_OBSERVATION", arm.id);
    const losses = Object.fromEntries(PREDICTIONS.map(model => {
      const prediction = predictions[model];
      requireGate(prediction.length === serial_observations.length && prediction.every(finiteUnit),
        "BLOCKED_FROZEN_PREDICTION", arm.id);
      const squared = window.reduce((sum, index) => sum + (serial_observations[index] - prediction[index]) ** 2, 0);
      return [model, Math.sqrt(squared / window.length) / divisor];
    }));
    return { id: arm.id, losses };
  })).sort((a, b) => a.id.localeCompare(b.id));
  const artifact = { schema: "qicn.paso4b.opaque-scores.v2", ...FLAGS, evidence_label: label,
    acquisition_sha256: bundle.chronology.acquisition.signed_record_sha256,
    freeze_sha256: bundle.chronology.freeze.signed_record_sha256, rows };
  validate("opaque_scores", artifact, 2);
  return artifact;
}

function scoreBlind(directory, trust) {
  requireBlindView(directory);
  const bundle = readChain(directory, trust, "acquisition", true);
  const config = bundle.artifacts.eb_extension_config;
  require("./schema.cjs").validate("eb_extension_config", config, 2);
  requireGate(config.mode === bundle.mode && config.evaluator_sha256 === require("./bench_v2.cjs").fingerprintV2()
    && config.nrmse_divisor > 0 && config.score_window.every(i => i < config.sample_times_s.length),
  "BLOCKED_EXTENSION_FROZEN_CONFIG");
  return scoreArtifacts(bundle);
}

function openAssignment(bundle) {
  const { opened_assignment: labels, label_commitment: commitment, execution_order: order,
    bench_physical_telemetry: telemetry, eb_extension_config: config, plant_uncertainty_cert: cert } = bundle.artifacts;
  const { validate } = require("./schema.cjs");
  validate("opened_assignment", labels, 2);
  validate("label_commitment", commitment, 2);
  const names = namesFor(bundle.mode);
  requireGate(digestRecord(labels) === commitment.opened_assignment_sha256
    && labels.blocks.length === order.blocks.length, "BLOCKED_ACQUISITION_LABEL_MATCH");
  const positions = Object.fromEntries(names.map(name => [name, new Set()]));
  const blocks = labels.blocks.map((label, i) => {
    const planned = order.blocks[i];
    const block = telemetry.blocks[i];
    const byId = new Map(label.arms.map(row => [row.id, row.name]));
    requireGate(label.id === planned.id && planned.id === block.id && label.arms.length === names.length
      && byId.size === names.length && names.every(name => [...byId.values()].includes(name))
      && planned.arm_ids.every(id => byId.has(id)), "BLOCKED_ACQUISITION_LABEL_MATCH", label.id);
    const revealed = block.arms.map((arm, j) => {
      const name = byId.get(arm.id);
      positions[name].add(j);
      return { ...arm, name };
    });
    return { ...block, arms: revealed.filter(arm => arm.name !== REFERENCE),
      intact_reference: revealed.find(arm => arm.name === REFERENCE) };
  });
  requireGate(Object.values(positions).every(set => set.size > 1), "BLOCKED_INTRA_BLOCK_ORDER_OR_ARM_TIME");
  auditTelemetry(blocks, config, cert.model);
  return blocks;
}

module.exports = { FLAGS, PHYSICAL_ARMS, PREDICTIONS, forbidLabels, namesFor, validateSchedule,
  auditChronology, ingestOpaque, scoreArtifacts, scoreBlind, openAssignment };
