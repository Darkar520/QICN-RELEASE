"use strict";

const crypto = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");
const { DRY_RUN, RECORD_TYPES, digestRecord } = require("../lib/campaign-provenance");
const { analyze, PENDING, requireGate, saveJson, sha256 } = require("./common.cjs");
const { TRUST_SCHEMA, JOINT, STANDALONE, readChain, blindView, signStage } = require("./custody.cjs");
const { FLAGS, PHYSICAL_ARMS, namesFor, ingestOpaque, scoreBlind } = require("./blind_bench.cjs");
const { MEMORY, CONTRASTS, writeFreezeV2 } = require("./bench_v2.cjs");
const { FAMILIES, memoryAnalysis, fitMemory, blockIdentity } = require("./memory_contract.cjs");
const { syntheticModel } = require("./simulator.cjs");

const STRUCTURAL = "structural_projection";
const CONTROL = "generic_memory_control";
const TIME = Date.UTC(2026, 10, 27);
const TIMES = Object.fromEntries(RECORD_TYPES.map((phase, i) =>
  [phase, new Date(TIME + i * 4 * 60 * 60 * 1000).toISOString()]));
const SAMPLING = Array.from({ length: 25 }, (_, i) => i / 100);
const TRAINING_WINDOW = Array.from({ length: 9 }, (_, i) => i);
const DIAGNOSTIC_WINDOW = [3, 4, 5];
const DIVISOR = 3;
const TRUE_COEFFICIENTS = [0.5, 0.23, -0.14, 1.65, 0.32, 0.15, 0.14, 0.45, -0.3];
const VOLTAGE = { unit: "V", lower: 0, upper: 1 };
const MATCHED_TARGET = { sham: "sham", erase: "sham", transplant: "transplant", sham_off: "sham_off",
  erase_off: "sham_off", off_target_switch: "sham", intact_reference: "sham" };
const ALLOCATION_IDS = [...CONTRASTS.map(([id]) => id), MEMORY];
const sample = (unit, value) => ({ unit, value });
const rowsFor = (prefix, size, factory) => Array.from({ length: size }, (_, i) => factory(prefix, i));

function uniform(stream, block, sampleIndex = 0) {
  return crypto.createHash("sha256").update([stream, block, sampleIndex].join(":"))
    .digest().readUInt32BE() / 2 ** 32;
}

function noise(stream, block, sampleIndex = 0) {
  return 2 * uniform(stream, block, sampleIndex) - 1;
}

function identify(stream, i) {
  return { id: stream + "-" + i, preparation_sha256: sha256(stream + ":preparation:" + i),
    donor_id: sha256(stream + ":donor:" + i).slice(0, 24) };
}

function makeConfig(mode, label, regime) {
  const channels = prefix => [1, 2].map(j => ({ id: prefix + j, unit: "V" }));
  const input_channels = channels("actuator-");
  const output_channels = channels("sensor-");
  const score_window = regime === STRUCTURAL ? [20, 21, 22] : [1, 2, 3];
  return {
    schema: "qicn.paso4b.extension-config.v2", ...FLAGS, evidence_label: label, mode,
    input_channels, output_channels, state_channels: channels("state-"),
    sensor_actuator_map: input_channels.map((x, i) => ({ actuator: x.id, sensor: output_channels[i].id })),
    feature_channels: Array.from({ length: 7 }, () => VOLTAGE), signal_channel: VOLTAGE,
    sample_times_s: SAMPLING, score_step: score_window[0], score_window, nrmse_divisor: DIVISOR,
    training_window: TRAINING_WINDOW, rival_validation_window: DIAGNOSTIC_WINDOW,
    phase_reference_rad: 0, telemetry_limits: { relay_load_max: 0.15, relay_load_delta: 0.001,
      pickup: 0.001, drift: 0.001, noise: 0.001, recovery: 0.05, saturation: 0 }
  };
}

function driveCase(stream, i, name, regime, active, variant = 0) {
  const own = (key, t = 0) => noise(stream + ":" + key, i, t);
  const sign = variant === 0 ? (own("sign") > 0 ? 1 : -1) : variant;
  const basic = [0.112 + 0.006 * own("memory-1"), 0.085 + 0.008 * own("memory-2")];
  const x = [0.030 * own("state-1"), 0.030 * own("state-2")];
  const prev = [0.5 * x[0] + 0.015625 * x[1], 0.015625 * x[0] + 0.5 * x[1]];
  const offset = name === "transplant" ? -sign : sign;
  const memory = name.startsWith("erase") ? [0, 0] : basic.map((radius, axis) =>
    radius * offset * (axis === 0 ? 1 : (own("polarity-2") > 0 ? 1 : -1)));
  const inputs = SAMPLING.map((_, j) => {
    if (name === "no_pulse") return [0, 0];
    const activity = active ? 0.10 : regime === STRUCTURAL ? 0.006 : 0.026;
    const on = ["erase_off", "sham_off"].includes(name) ? 0 : 0.003;
    const u1 = activity * own("drive-1", j);
    const u2 = activity * own("drive-2", j) + on * own("adaptation-drive", j);
    return [u1, name === "off_target_switch" ? u2 - 0.0002 * own("outside-relay", j) : u2];
  });
  return { initial_state: [...x, ...memory, ...prev], inputs };
}

function observe(model, regime, trials, stream, quiet = false) {
  const truth_weights = TRUE_COEFFICIENTS.map((value, i) => regime === CONTROL && i === 3 ? 2.4 : value);
  const run = memoryAnalysis("simulate", { model, rows: trials, truth_weights,
    family: regime === STRUCTURAL ? "qicn" : "m1" });
  return run.scores.map((row, index) => {
    const { name, initial_state, inputs } = trials[index];
    const draw = digestRecord({ name: name ?? "trial", initial_state, inputs });
    const observed = row.map((value, j) => value + (quiet ? 0 : 0.0003 * noise(stream, draw, j)));
    requireGate(observed.every(value => value >= 0 && value <= 1), "BLOCKED_PHYSICAL_RANGE");
    return { observed, state: run.states[index], output: run.sensor[index] };
  });
}

function trainingBlocks(model, regime, stream) {
  const blocks = rowsFor(stream, 32, (group, i) =>
    ({ ...identify(group, i), rows: [-1, 1].map(sign => driveCase(group, i, "sham", regime, true, sign)) }));
  const measured = observe(model, regime, blocks.flatMap(x => x.rows), stream + ":sensor");
  let n = 0;
  return blocks.map(block => {
    const rows = block.rows.map(source => ({ ...source, observed: measured[n++].observed }));
    return { ...block, content_sha256: digestRecord(rows), rows };
  });
}

function makePlanBlocks(stream, size, mode, regime, template) {
  return rowsFor(stream, size, (group, i) => {
    const id = template?.labels.blocks[i].id ?? identify(group, i).id;
    const block = { ...identify(group, i), id, donor_id: template?.labels.blocks[i].donor_id ?? identify(group, i).donor_id };
    const assigned = template ? 2 * template.labels.blocks[i].assigned_class - 1 : 0;
    const part = namesFor(mode).map(name => ({
      ...driveCase(group, i, name, regime, false, assigned), id: crypto.randomBytes(16).toString("hex"), name
    }));
    // Sorting independent continuous keys gives each fixed roster member a different position across blocks.
    const arms = part.map(arm => ({ arm, sort: crypto.randomBytes(16) }))
      .sort((a, b) => Buffer.compare(a.sort, b.sort)).map(({ arm }) => arm);
    return { ...block, arms };
  });
}

function expandForecasts(blocks, models, label) {
  const predicted = Object.fromEntries(FAMILIES.map(name => [name,
    new Map(models.forecasts[name].map(x => [x.id, x.values]))]));
  const rows = blocks.flatMap(block => {
    const names = new Map(block.arms.map(x => [x.name, x.id]));
    return block.arms.map(({ id, name }) => ({ id, predictions: {
      reference: predicted.qicn.get(names.get(MATCHED_TARGET[name] ?? name)),
      ...Object.fromEntries(FAMILIES.map(family => [family, predicted[family].get(id)]))
    } }));
  }).sort((a, b) => a.id.localeCompare(b.id));
  return { schema: "qicn.paso4b.opaque-forecasts.v2", ...FLAGS, evidence_label: label, rows };
}

function makeForecastInput(blocks) {
  return blocks.flatMap(block => block.arms.map(({ id, initial_state, inputs }) => ({ id, initial_state, inputs })))
    .sort((a, b) => a.id.localeCompare(b.id));
}

function rms(observed, forecast, window) {
  return Math.sqrt(window.reduce((sum, i) => sum + (observed[i] - forecast[i]) ** 2, 0) / window.length)
    / DIVISOR;
}

function lossesFromPilot(blocks, model, regime, forecasts, stream, window) {
  const geometry = new Map(forecasts.rows.map(x => [x.id, x.predictions]));
  const observations = observe(model, regime, blocks.flatMap(b => b.arms), stream);
  let cursor = 0;
  return blocks.map(({ id, preparation_sha256, donor_id, arms }) => {
    const paired = arms.map(arm => ({ ...arm, observed: observations[cursor++].observed }));
    const sampled = paired.map(arm => [arm.name,
      Object.fromEntries(Object.entries(geometry.get(arm.id)).map(([name, forecast]) => [name, rms(arm.observed, forecast, window)]))]);
    const rows = Object.fromEntries(sampled);
    const losses = Object.fromEntries(PHYSICAL_ARMS.map(name => [name, rows[name].reference]));
    for (const family of FAMILIES) {
      losses["model_" + family] = PHYSICAL_ARMS.reduce((sum, name) => sum + rows[name][family], 0) / PHYSICAL_ARMS.length;
    }
    const traces = paired.map(({ inputs, observed }) => digestRecord({ inputs, observed })).sort();
    return { id, preparation_sha256, donor_id, content_sha256: digestRecord(traces), losses };
  });
}

function instrumentPilot(model, regime, window) {
  const tag = "instrument-" + regime;
  const trials = rowsFor(tag, 20, (stream, i) => driveCase(stream, i, "sham", regime, true));
  const clean = observe(model, regime, trials, tag, true);
  const left = observe(model, regime, trials, tag + ":left");
  const right = observe(model, regime, trials, tag + ":right");
  return trials.map((source, i) => {
    const reference = 0;
    const repeats = [rms(clean[i].observed, left[i].observed, window), rms(clean[i].observed, right[i].observed, window)];
    return { ...identify(tag, i), reference, repeats,
      content_sha256: digestRecord({ source, reference: clean[i].observed,
        repeated: [left[i].observed, right[i].observed] }) };
  });
}

function buildPlanning(mode, regime, label = DRY_RUN) {
  const model = syntheticModel(label);
  const config = makeConfig(mode, label, regime);
  const training = trainingBlocks(model, regime, "train-" + regime);
  const validation = trainingBlocks(model, regime, "rival-diagnostic-" + regime);
  const effect = makePlanBlocks("effect-" + regime, 24, STANDALONE, regime);
  const support = makePlanBlocks("support-" + regime, 24, STANDALONE, regime);
  const pilotForecasts = fitMemory(model, config, training, validation, makeForecastInput([...effect, ...support]));
  const forecasts = expandForecasts([...effect, ...support], pilotForecasts, label);
  const specification = {
    mode, planning_regime: regime, evidence_label: label, family_alpha: "1/20", max_arm_loss: "0.10",
    instrument_transfer_bound: "0.0002", control_resolution: "0.049",
    allocations: Object.fromEntries(ALLOCATION_IDS.map(id => [id, mode === JOINT ? "1/240" : "1/120"])),
    decision_margins: { erasure_drop: "0.015", transplant_gain: "0.015", plasticity_off_erasure_drop: "0.015",
      sham_equivalence: "0.049", off_target_equivalence: "0.049", [MEMORY]: "0.004" },
    instrument_pilot: instrumentPilot(model, regime, config.score_window),
    effect_pilot: lossesFromPilot(effect, model, regime, forecasts, "effect-sensor-" + regime, config.score_window),
    support_audit: lossesFromPilot(support, model, regime, forecasts, "support-sensor-" + regime, config.score_window),
    training_manifest: training.map(blockIdentity), rival_validation_manifest: validation.map(blockIdentity),
    reserve_manifest: [],
    ...(mode === JOINT ? { legacy: { alpha: "0.025", pulse_alpha: "0.005", pulse_equivalence: "0.10",
      pulse_bias_bound: "0.002", schedule_floor: 2048 } } : {})
  };
  const { provisional_n: n_frozen } = analyze("plan_count", specification);
  return { model, config, training, validation, specification, n_frozen };
}

function buildRaw(planned, model, config, regime) {
  const measurements = observe(model, regime, planned.flatMap(block => block.arms), "reserve-sensor-" + regime);
  const channelData = (kind, trace) => config[kind + "_channels"].map((channel, j) =>
    ({ ...channel, values: trace.map(row => row[j]) }));
  let cursor = 0;
  const blocks = planned.map(({ id, preparation_sha256, donor_id, arms }) => ({
    id, preparation_sha256, donor_id,
    arms: arms.map(arm => {
      const { observed, state, output } = measurements[cursor];
      const sampleIndex = ++cursor;
      const start = TIME + 1 + sampleIndex * 275;
      const jitter = k => noise("bench-aux:" + k, sampleIndex);
      const telemetry = {
        relay_load: sample("A", 0.12 + 0.0001 * jitter("current")),
        pickup: sample("V", 0.0002 + 0.00004 * jitter("pickup")),
        drift: sample("V", 0.00015 + 0.00004 * jitter("drift")),
        noise: sample("V", 0.0003),
        recovery: sample("s", 0.03), saturation: sample("1", 0),
        phase: sample("rad", 0.001 * jitter("phase")), phase_reference_rad: config.phase_reference_rad,
        operating_traces: {
          state: channelData("state", state), input: channelData("input", arm.inputs), output: channelData("output", output)
        },
        reset_replicates: ["low", "high"].map((initial_endpoint, j) => ({
          initial_endpoint, unit: model.reset.unit, final: model.domain.stop_radii.map((r, k) =>
            model.reset.increments.reduce((value, increments) =>
              Math.max(-r, Math.min(r, value + increments[k])), (2 * j - 1) * r)
              + 0.00004 * jitter("reset-" + j + "-" + k))
        }))
      };
      const at = config.score_step;
      const features = [observed[at], 0.5 + state[at][0], 0.5 + state[at][1], 0.5 + output[at][0],
        0.5 + output[at][1], 0.5 + arm.inputs[at][0], 0.5 + arm.inputs[at][1]];
      return { id: arm.id, started_at: new Date(start).toISOString(), ended_at: new Date(start + 250).toISOString(),
        time_s: SAMPLING, signal: observed.map(value => sample("V", value)),
        features: features.map(value => sample("V", value)), telemetry };
    })
  }));
  return { schema: "qicn.paso4b.raw-bench.v2", ...FLAGS, evidence_label: config.evidence_label, blocks };
}

function makeCampaignV2(output, options = {}) {
  const { mode = STANDALONE, regime = STRUCTURAL, origin = DRY_RUN, times = TIMES,
    mutatePhysical = () => {}, mutateAcquisition = () => {}, mutateFreeze = () => {},
    beforeAcquisition = () => {}, transformReserve = blocks => blocks,
    reserveStream = "reserve-" + regime + "-" + mode,
    forceInvalidScoreChain = false, legacyHarness } = options;
  const label = origin === DRY_RUN ? DRY_RUN : PENDING;
  const planning = options.planning ?? buildPlanning(mode, regime, label);
  const { model, config, training, validation, n_frozen } = planning;
  const specification = structuredClone(planning.specification);
  const directory = path.join(output, "bundle");
  const blind = path.join(output, "blind");
  fs.mkdirSync(directory);
  const planned = transformReserve(makePlanBlocks(reserveStream, n_frozen, mode, regime, legacyHarness?.template));
  specification.reserve_manifest = planned.map(({ id, preparation_sha256 }) => ({ id, preparation_sha256 }));
  const forecast = fitMemory(model, config, training, validation, makeForecastInput(planned));
  const envelope = schema => ({ schema, ...FLAGS, evidence_label: label });
  const labels = { ...envelope("qicn.paso4b.opened-assignment.v2"), salt: crypto.randomBytes(32).toString("hex"),
    blocks: planned.map(({ id, arms }) => ({ id, arms: arms.map(({ id: armId, name }) => ({ id: armId, name })) })) };
  const components = {
    model, specification, config,
    execution_order: { ...envelope("qicn.paso4b.execution-order.v2"),
      blocks: planned.map(({ id, arms }) => ({ id, arm_ids: arms.map(x => x.id) })) },
    opaque_forecasts: expandForecasts(planned, forecast, label),
    label_commitment: { ...envelope("qicn.paso4b.label-commitment.v2"), opened_assignment_sha256: digestRecord(labels) },
    memory_rival_fit: forecast.artifact
  };
  mutateFreeze(components);
  const keys = Object.fromEntries(RECORD_TYPES.map(role => [role, crypto.generateKeyPairSync("ed25519")]));
  const context = { campaign_id: "qicn-paso4b-1b-" + regime + "-" + mode, origin, mode };
  const linked = legacyHarness?.bind(directory, planned, context, keys, times);
  const sign = phase => signStage(directory, phase, keys[phase].privateKey,
    { ...context, legacy_record_sha256: linked?.sign(phase) }, times[phase]);
  writeFreezeV2(directory, components, context);
  const trust = {
    schema: TRUST_SCHEMA, freeze_record_sha256: sign("freeze"), legacy_freeze_sha256: linked?.freeze ?? null,
    role_public_keys: Object.fromEntries(RECORD_TYPES.map(role => [role,
      keys[role].publicKey.export({ type: "spki", format: "pem" })]))
  };
  saveJson(output, "trust", trust);
  const frozen = readChain(directory, trust, "freeze");
  beforeAcquisition(frozen);
  const raw = buildRaw(planned, model, config, regime);
  mutatePhysical(raw, labels);
  const rawBytes = Buffer.from(JSON.stringify(raw) + "\n");
  fs.writeFileSync(path.join(output, "bench-raw.json"), rawBytes, { flag: "wx" });
  const acquired = ingestOpaque(rawBytes, frozen, Date.parse(times.acquisition));
  const originalAcquisition = forceInvalidScoreChain ? structuredClone(acquired) : null;
  mutateAcquisition(acquired);
  for (const [name, artifact] of Object.entries(acquired)) saveJson(directory, name, artifact);
  linked?.acquire(raw, acquired);
  sign("acquisition");
  blindView(directory, blind);
  const scores = forceInvalidScoreChain
    ? require("./blind_bench.cjs").scoreArtifacts({ ...frozen,
      artifacts: { ...frozen.artifacts, ...originalAcquisition },
      chronology: { ...frozen.chronology, acquisition: { time: Date.parse(times.acquisition), signed_record_sha256: "0".repeat(64) } } })
    : scoreBlind(blind, trust);
  saveJson(directory, "opaque_scores", scores);
  sign("score");
  saveJson(directory, "opened_assignment", labels);
  sign("unblind");
  saveJson(directory, "review_decision", { ...envelope("qicn.paso4b.review-decision.v2"),
    decision: "authorize_protocol_review", rationale: "Civil simulation protocol verification." });
  sign("review");
  return { directory, blind, trust, rawBytes, planning };
}

module.exports = { STRUCTURAL, CONTROL, TIMES, buildPlanning, makeCampaignV2 };
