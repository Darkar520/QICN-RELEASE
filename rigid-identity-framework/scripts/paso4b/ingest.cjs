"use strict";

const { ARMS, PULSE_ARMS } = require("../lib/campaign-cn3");
const { digestRecord, isDigest } = require("../lib/campaign-provenance");
const { PENDING, requireGate, sha256 } = require("./common.cjs");

const OFF_TARGET = "off_target_switch";
const REFERENCE = "intact_reference";
const DRY = "internal_dry_run_not_external_evidence";
const TELEMETRY = {
  relay_load: "A", pickup: "V", drift: "V", noise: "V",
  recovery: "s", saturation: "1", phase: "rad"
};

const finite = value => typeof value === "number" && Number.isFinite(value);
const utc = value => typeof value === "string" && Number.isFinite(Date.parse(value))
  && new Date(value).toISOString() === value;
const number = value => typeof value === "number" ? value
  : typeof value === "string" && /^-?\d+(?:[./]\d+)?$/.test(value)
    ? value.split("/").map(Number).reduce((a, b) => a / b)
    : NaN;

function scalar(sample, mapping) {
  requireGate(sample?.unit === mapping?.unit && typeof mapping.unit === "string" && finite(sample.value),
    "BLOCKED_PHYSICAL_UNITS");
  requireGate(finite(mapping.lower) && finite(mapping.upper) && mapping.upper > mapping.lower
    && sample.value >= mapping.lower && sample.value <= mapping.upper, "BLOCKED_PHYSICAL_RANGE");
  return (sample.value - mapping.lower) / (mapping.upper - mapping.lower);
}

function deriveArm(arm, config) {
  const { sample_times_s: expected, feature_channels: channels, signal_channel: signal } = config;
  requireGate(Array.isArray(expected) && expected.length >= 2 && expected[0] === 0
    && expected.every((time, i) => finite(time) && (i === 0 || time > expected[i - 1])),
    "BLOCKED_SAMPLE_CLOCK");
  requireGate(Array.isArray(arm.time_s) && arm.time_s.length === expected.length
    && arm.time_s.every((time, i) => time === expected[i])
    && Array.isArray(arm.signal) && arm.signal.length === expected.length, "BLOCKED_SAMPLE_CLOCK");
  requireGate(Array.isArray(channels) && Array.isArray(arm.features)
    && arm.features.length === channels.length && config.score_step >= 0
    && Number.isInteger(config.score_step) && config.score_step < expected.length, "BLOCKED_FEATURE_CHANNELS");
  const samples = arm.signal.map(value => scalar(value, signal));
  return {
    id: arm.id, f: arm.features.map((value, i) => scalar(value, channels[i])),
    z_op: samples[config.score_step], serial_observations: samples
  };
}

function auditTelemetry(blocks, config, model) {
  const limits = config.telemetry_limits;
  const reset = model.reset;
  const stopRadii = model.domain.stop_radii.map(number);
  const target = reset.target.map(number);
  const resetTolerance = number(reset.tolerance);
  const phaseTolerance = number(model.phase.tolerance_rad);
  const circularPhase = (observed, reference) => Math.abs(Math.atan2(
    Math.sin(observed - reference), Math.cos(observed - reference)));
  for (const block of blocks) {
    const auditArms = [...block.arms, block.intact_reference];
    const phases = auditArms.every(arm => finite(arm.telemetry.phase_reference_rad));
    requireGate(phases, "BLOCKED_PHASE_ALIGNMENT", block.id);
    for (const arm of auditArms) {
      const row = arm.telemetry;
      for (const [field, unit] of Object.entries(TELEMETRY)) {
        const sample = row[field];
        requireGate(sample?.unit === unit && finite(sample.value),
          "BLOCKED_PHYSICAL_TELEMETRY_UNITS", { block: block.id, field });
      }
      const artifact = { block: block.id, arm: arm.name };
      for (const [field, domain] of [["state", "state_radius"], ["input", "input_radius"],
        ["output", "output_radius"]]) {
        const channels = config[field + "_channels"];
        const radii = model.domain[domain].map(number);
        const traces = row.operating_traces[field];
        requireGate(Array.isArray(traces) && traces.length === channels.length
          && traces.every((trace, j) => trace.id === channels[j].id && trace.unit === channels[j].unit
            && Array.isArray(trace.values) && trace.values.length === config.sample_times_s.length
            && trace.values.every(x => finite(x) && Math.abs(x) <= radii[j])),
        "BLOCKED_PHYSICAL_DOMAIN", { ...artifact, field });
      }
      for (const field of ["pickup", "drift", "noise", "recovery", "saturation"]) {
        requireGate(finite(limits[field]) && row[field].value >= 0 && row[field].value <= limits[field],
          "BLOCKED_RELAY_OR_SENSOR_ARTIFACT", { ...artifact, field });
      }
      requireGate(row.relay_load.value >= 0 && row.relay_load.value <= limits.relay_load_max,
        "BLOCKED_RELAY_OR_SENSOR_ARTIFACT", { ...artifact, field: "relay_load" });
      requireGate(row.phase_reference_rad === config.phase_reference_rad && (!model.phase.transverse_delta_iss
        || circularPhase(row.phase.value, row.phase_reference_rad) <= phaseTolerance),
      "BLOCKED_PHASE_ALIGNMENT", artifact);
      requireGate(Array.isArray(row.reset_replicates) && row.reset_replicates.length === 2
        && row.reset_replicates.every((rep, i) => rep?.initial_endpoint === (i === 0 ? "low" : "high")
          && rep.unit === model.reset.unit && Array.isArray(rep.final) && rep.final.length === target.length
          && rep.final.every((x, j) => finite(x) && Math.abs(x) <= stopRadii[j]
            && Math.abs(x - target[j]) <= resetTolerance)), "BLOCKED_RESET_RESIDUAL_MEMORY", artifact);
    }
    const byName = Object.fromEntries(block.arms.map(arm => [arm.name, arm.telemetry]));
    byName[REFERENCE] = block.intact_reference.telemetry;
    for (const [a, b] of [["sham", "erase"], ["sham_off", "erase_off"], ["sham", OFF_TARGET], ["sham", REFERENCE]]) {
      requireGate(Math.abs(byName[a].relay_load.value - byName[b].relay_load.value) <= limits.relay_load_delta,
        "BLOCKED_RELAY_OR_SENSOR_ARTIFACT", { block: block.id, arms: [a, b], field: "relay_load_delta" });
    }
  }
}

function ingest(rawBytes, design, schedule, plan, config, model, timeline) {
  const raw = JSON.parse(rawBytes);
  const common = { evidence_label: plan.evidence_label, external_support_certified: false };
  const expected = plan.specification.reserve_manifest;
  requireGate(raw.schema === "qicn.paso4b.raw-bench.v1" && raw.evidence_label === plan.evidence_label
    && [DRY, PENDING].includes(raw.evidence_label) && raw.external_support_certified === false,
  "BLOCKED_EVIDENCE_LABEL");
  requireGate(Array.isArray(raw.blocks) && raw.blocks.length === plan.n_frozen
    && expected.length === raw.blocks.length && design.cn3.independent_blocks === plan.n_frozen,
  "BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER");
  requireGate(utc(timeline.freeze) && utc(timeline.acquisition)
    && Date.parse(timeline.freeze) < Date.parse(timeline.acquisition), "BLOCKED_ACQUISITION_CHRONOLOGY");
  const ledger = {};
  for (const key of ["id", "content_sha256", "preparation_sha256"]) {
    ledger[key] = new Set([
      ...plan.specification.instrument_pilot, ...plan.specification.effect_pilot,
      ...plan.specification.support_audit
    ].map(row => row[key]));
  }
  const seenDonors = new Set();
  const ids = new Set(schedule.map(row => row.id));
  const extraIds = new Set();
  const observations = [];
  const blockOrder = [];
  const requiredNames = [...ARMS, ...PULSE_ARMS, OFF_TARGET];
  let previous = Date.parse(timeline.freeze);
  const close = Date.parse(timeline.acquisition);
  const blocks = raw.blocks.map((row, i) => {
    const { id, preparation_sha256, donor_id, acquired_at } = row;
    requireGate(id === expected[i].id && preparation_sha256 === expected[i].preparation_sha256,
      "BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER");
    const time = Date.parse(acquired_at);
    requireGate(utc(acquired_at) && time > previous && time < close,
      "BLOCKED_ACQUISITION_CHRONOLOGY", id);
    previous = time;
    requireGate(isDigest(preparation_sha256) && typeof donor_id === "string" && !!donor_id
      && donor_id !== id && !seenDonors.has(donor_id), "BLOCKED_INDEPENDENCE_RECORD", id);
    seenDonors.add(donor_id);
    requireGate(Array.isArray(row.arms) && row.arms.length === requiredNames.length
      && requiredNames.every(name => row.arms.some(arm => arm.name === name))
      && row.intact_reference?.name === REFERENCE, "BLOCKED_PHYSICAL_ARM_SET", id);
    const physicalContent = [...row.arms, row.intact_reference].map(
      ({ name, time_s, signal, features, telemetry }) => ({ name, time_s, signal, features, telemetry }))
      .sort((a, b) => a.name.localeCompare(b.name));
    const content_sha256 = digestRecord(physicalContent);
    const commitment = { id, donor_id, preparation_sha256, content_sha256, acquired_at };
    for (const [key, seen] of Object.entries(ledger)) {
      requireGate(!seen.has(commitment[key]), "BLOCKED_CIRCULAR_PILOT_LEAKAGE", { id, key });
      seen.add(commitment[key]);
    }
    blockOrder.push(commitment);
    let off_target_observation;
    for (const arm of row.arms) {
      const measured = deriveArm(arm, config);
      if (arm.name === OFF_TARGET) {
        requireGate(arm.id === config.off_target_schedule?.[id]?.id && !extraIds.has(arm.id)
          && !ids.has(arm.id), "BLOCKED_OFF_TARGET_SCHEDULE", id);
        extraIds.add(arm.id);
        off_target_observation = measured;
      } else {
        requireGate(ids.delete(arm.id), "BLOCKED_FROZEN_ARM_SCHEDULE", id);
        observations.push(measured);
      }
    }
    return { ...commitment, arms: row.arms.map(({ id, name, telemetry }) => ({ id, name, telemetry })),
      off_target_observation, intact_reference: { name: REFERENCE, telemetry: row.intact_reference.telemetry,
        observation: deriveArm(row.intact_reference, config) } };
  });
  requireGate(ids.size === 0, "BLOCKED_FROZEN_ARM_SCHEDULE");
  auditTelemetry(blocks, config, model);
  observations.sort((a, b) => a.id.localeCompare(b.id));
  return {
    observations_sealed: observations,
    bench_physical_telemetry: { schema: "qicn.paso4b.telemetry.v1",
      raw_sha256: sha256(rawBytes), ...common, blocks },
    independence_record: { schema: "qicn.paso4b.independence.v1", ...common,
      basis: raw.evidence_label === DRY ? "separate_deterministic_simulator_streams"
        : "prospective_independence_requires_external_documentation",
      blocks: blockOrder }
  };
}

module.exports = { OFF_TARGET, REFERENCE, TELEMETRY, auditTelemetry, deriveArm, ingest };
