"use strict";

const crypto = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");
const { prepareFixture } = require("../lib/campaign-fixture");
const { blindCampaign } = require("../lib/external-campaign-kit");
const { digestRecord, writePhaseRecord, RECORD_TYPES, TRUST_SCHEMA, DRY_RUN, EXTERNAL_CANDIDATE } =
  require("../lib/campaign-provenance");
const { SCHEMA, PENDING, ACQUISITION, createManifest, requireGate, sha256,
  loadJson, saveJson } = require("./common.cjs");
const { prepareFreeze, verifyFreeze } = require("./prepare.cjs");
const { ingest, TELEMETRY, OFF_TARGET, REFERENCE } = require("./ingest.cjs");

const N = 2048;
const TIME = Date.UTC(2026, 10, 27);
const SAMPLE_TIMES = Array.from({ length: 9 }, (_, i) => i / 100);
const timeline = Object.fromEntries(RECORD_TYPES.map((phase, i) =>
  [phase, new Date(TIME + i * 10_000).toISOString()]));
const diagonal = (diagonalValue, other) => [[diagonalValue, other], [other, diagonalValue]];
const matvec = (matrix, x) => matrix.map(row => row.reduce((acc, a, i) => acc + a * x[i], 0));
const plus = (x, y) => x.map((u, i) => u + y[i]);
const clamp = (x, r) => Math.min(r, Math.max(-r, x));
const channels = (prefix, unit) => [1, 2].map(j => ({ id: prefix + j, unit }));
const voltage = { unit: "V", lower: 0, upper: 1 };
const sample = (unit, value) => ({ unit, value });

function random(domain, block, index = 0) {
  return crypto.createHash("sha256").update([domain, block, index].join(":"))
    .digest().readUInt32BE() / 2 ** 32;
}

function syntheticModel(label = DRY_RUN) {
  return {
    evidence_label: label, search_power: 8, impulse_terms: 24,
    boxes: {
      A: { nominal: diagonal(0.25, 0.0625), delta: diagonal(0.0078125, 0.00390625) },
      B: { nominal: diagonal(0.25, 0.015625), delta: diagonal(0.00390625, 0.001953125) },
      C: { nominal: diagonal(0.5, 0.015625), delta: diagonal(0.0078125, 0.001953125) },
      direct: { nominal: diagonal(0.03125, 0.00390625), delta: diagonal(0.001953125, 0.0009765625) },
      stop_weights: { nominal: diagonal(0.0625, 0.015625), delta: diagonal(0.00390625, 0.001953125) }
    },
    domain: { state_radius: [0.35, 0.35], input_radius: [0.2, 0.2], output_radius: [0.25, 0.25],
      stop_radii: [0.125, 0.125] },
    reset: { unit: "V", increments: [[0.4, 0.4], [-0.125, -0.125]],
      delta_increment: [[0.00001, 0.00001], [0.00001, 0.00001]], sensor_indices: [0, 1],
      target: [0, 0], tolerance: 0.001 },
    phase: { transverse_delta_iss: true, tolerance_rad: 0.02 }
  };
}

function identity(kind, i) {
  return { id: kind + "-" + i, preparation_sha256: sha256(kind + ":preparation:" + i) };
}

function pilotGroup(kind, size, simulate) {
  return Array.from({ length: size }, (_, i) => {
    const results = simulate(i);
    return { ...identity(kind, i), content_sha256: digestRecord(results), ...results };
  });
}

function specification(label = DRY_RUN) {
  const stagedLosses = (domain, i) => {
    const noise = k => (random(domain + ":" + k, i) - 0.5) * 0.003;
    return {
      losses: {
        sham: 0.003 + noise("sham"), erase: 0.083 + noise("erase"),
        transplant: 0.003 + noise("transplant"), sham_off: 0.003 + noise("sham_off"),
        erase_off: 0.083 + noise("erase_off"), off_target_switch: 0.003 + noise("off_target"),
        intact_reference: 0.003 + noise("intact")
      }
    };
  };
  return {
    evidence_label: label, family_alpha: "0.05", max_arm_loss: "0.10",
    instrument_transfer_bound: "0.00020",
    allocations: {
      erasure_drop: "0.005", transplant_gain: "0.005", plasticity_off_erasure_drop: "0.005",
      sham_equivalence: "0.005", off_target_equivalence: "0.005"
    },
    decision_margins: {
      erasure_drop: "0.015", transplant_gain: "0.015", plasticity_off_erasure_drop: "0.015",
      sham_equivalence: "0.049", off_target_equivalence: "0.049"
    },
    legacy: { alpha: "0.025", pulse_alpha: "0.005",
      pulse_equivalence: "0.10", pulse_bias_bound: "0.002", schedule_floor: N },
    instrument_pilot: pilotGroup("instrument", 24, i => {
      const reference = (i + 1) / 1024;
      const form = k => reference + (random("instrument:" + k, i) - 0.5) / 1024;
      return { reference, repeats: [form("a"), form("b")] };
    }),
    effect_pilot: pilotGroup("effects", 24, i => stagedLosses("effects", i)),
    support_audit: pilotGroup("support", 24, i => stagedLosses("support", i)),
    reserve_manifest: Array.from({ length: N }, (_, i) => identity("holdout", i))
  };
}

function runLure(model, name, block, sign) {
  const { A, B, C, direct, stop_weights: weights } = model.boxes;
  let state = [0, 0];
  let memory = [0, 0];
  let previous = [0, 0];
  const traces = { state: [], input: [], output: [] };
  for (const [i, time] of SAMPLE_TIMES.entries()) {
    const observed = matvec(C.nominal, state);
    memory = memory.map((m, j) => clamp(m + observed[j] - previous[j], model.domain.stop_radii[j]));
    const motion = Math.sin(40 * Math.PI * time);
    const disturbance = 0.005 * (2 * random("lure:" + name, block, i) - 1);
    const drive = [sign * 0.14 * motion + disturbance,
      0.09 * Math.sin(40 * Math.PI * time + Math.PI / 3) - disturbance];
    if (name === "no_pulse") drive.fill(0);
    if (name === OFF_TARGET) drive[1] = -drive[1];
    const returned = name === "feedback_off" ? [0, 0] :
      plus(matvec(direct.nominal, observed), matvec(weights.nominal, memory));
    traces.state.push(state);
    traces.input.push(drive);
    traces.output.push(observed);
    state = plus(matvec(A.nominal, state), matvec(B.nominal, plus(drive, returned)));
    previous = observed;
  }
  return traces;
}

function rawSimulatedBench(template, config, model) {
  const observations = new Map(template.observations_sealed.map(x => [x.id, x]));
  const forecasts = new Map(template.predictions.map(x => [x.id, x]));
  const blocks = template.labels.blocks.map((block, i) => {
    const { id, donor_id, arms } = block;
    const sign = 2 * block.assigned_class - 1;
    function runArm(opaque, name, baseline) {
      const simulatedSign = name.startsWith("erase") ? 0 : name === "transplant" ? -sign : sign;
      const traces = runLure(model, name, i, simulatedSign);
      const observed = observations.get(baseline);
      const prediction = forecasts.get(baseline).serial_predictions;
      const auxiliary = [OFF_TARGET, REFERENCE].includes(name);
      const signal = traces.output.map((y, j) => {
        const error = auxiliary ? 0.024 * (random("auxiliary:" + name, i, j) - 0.5)
          : 0.98 * (observed.serial_observations[j] - prediction[j]);
        return sample("V", prediction[j] + error + y[0] / 128);
      });
      const metrics = {
        relay_load: 0.12 + random("relay:" + name, i) / 4000,
        pickup: 0.0001 + random("pickup:" + name, i) / 8000,
        drift: 0.0001 + random("drift:" + name, i) / 8000,
        noise: 0.0005 + random("noise:" + name, i) / 8000,
        recovery: 0.03, saturation: 0, phase: 0.002 * (random("phase:" + name, i) - 0.5)
      };
      const telemetry = Object.fromEntries(Object.entries(metrics).map(([key, value]) =>
        [key, sample(TELEMETRY[key], value)]));
      telemetry.phase_reference_rad = config.phase_reference_rad;
      telemetry.reset_replicates = ["low", "high"].map((initial_endpoint, j) => {
        const final = model.domain.stop_radii.map((r, k) => model.reset.increments
          .reduce((prior, steps) => clamp(prior + steps[k], r), (j * 2 - 1) * r)
          + (random("reset:" + name + ":" + j, i, k) - 0.5) / 4000);
        return { initial_endpoint, unit: model.reset.unit, final };
      });
      telemetry.operating_traces = Object.fromEntries(Object.entries(traces).map(([key, trace]) =>
        [key, config[key + "_channels"].map((channel, j) => ({ ...channel, values: trace.map(row => row[j]) }))]));
      return { id: opaque, name, time_s: SAMPLE_TIMES, signal,
        features: observed.f.map(value => sample("V", value)), telemetry };
    }
    const sham = arms.find(arm => arm.name === "sham").id;
    const offTarget = runArm(config.off_target_schedule[id].id, OFF_TARGET, sham);
    return {
      ...identity("holdout", i), donor_id, acquired_at: new Date(TIME + i + 1).toISOString(),
      arms: [...arms.map(arm => runArm(arm.id, arm.name, arm.id)), offTarget],
      intact_reference: runArm("reference-" + i, REFERENCE, sham)
    };
  });
  return { schema: "qicn.paso4b.raw-bench.v1", evidence_label: config.evidence_label,
    external_support_certified: false, blocks };
}

function readTemplate(root) {
  const directory = path.join(root, "legacy-template");
  fs.mkdirSync(directory);
  prepareFixture(directory);
  return Object.fromEntries(["design", "calibration", "schedule", "predictions", "observations_sealed",
    "labels", "operational_panel", "leak_audit", "acquisition_lineage"].map(name => [name, loadJson(directory, name)]));
}

function configFor(template, label) {
  const forecasts = new Map(template.predictions.map(x => [x.id, x]));
  const input = channels("actuator-", "V");
  const output = channels("sensor-", "V");
  return {
    schema: SCHEMA, evidence_label: label, external_support_certified: false,
    input_channels: input, output_channels: output, state_channels: channels("state-", "V"),
    sensor_actuator_map: input.map((item, i) => ({ actuator: item.id, sensor: output[i].id })),
    signal_channel: voltage, feature_channels: Array.from({ length: 7 }, () => voltage),
    sample_times_s: SAMPLE_TIMES, score_step: 2, nrmse_divisor: 3, phase_reference_rad: 0,
    telemetry_limits: { relay_load_max: 0.15, relay_load_delta: 0.001, pickup: 0.001, drift: 0.001,
      noise: 0.001, recovery: 0.05, saturation: 0 },
    off_target_schedule: Object.fromEntries(template.labels.blocks.map(({ id, arms }) => [
      id, { id: sha256("off-target:" + id).slice(0, 24),
        frozen_prediction: forecasts.get(arms.find(arm => arm.name === "sham").id).fitted_prediction }
    ]))
  };
}

function makeCampaign(root, template, origin = DRY_RUN, times = timeline) {
  const folder = origin === DRY_RUN ? "internal" : "unattested-candidate";
  const directory = path.join(root, folder);
  const blind = path.join(root, folder + "-blind");
  fs.mkdirSync(directory);
  fs.mkdirSync(blind);
  const model = syntheticModel(origin === DRY_RUN ? DRY_RUN : PENDING);
  const spec = specification(model.evidence_label);
  const config = configFor(template, model.evidence_label);
  const design = structuredClone(template.design);
  design.alpha = Number(spec.legacy.alpha);
  design.alpha_allocation = Object.fromEntries(Object.entries(design.alpha_allocation)
    .map(([key, value]) => [key, value / 2]));
  design.assignment_risk.permutation_alpha = design.alpha_allocation.permutation;
  design.evidence_label = origin;
  design.types.external_witnesses = design.types.external_witnesses.map(witness => ({ ...witness, origin }));
  const frozen = prepareFreeze(directory, { ...template, design, config, model, specification: spec }, origin);
  const keys = Object.fromEntries(RECORD_TYPES.map(role => [role, crypto.generateKeyPairSync("ed25519")]));
  const campaign = { campaign_id: "qicn-paso4b-simulator-" + folder, origin };
  const sign = (target, role, review) =>
    writePhaseRecord(target, role, keys[role].privateKey, campaign, review, times[role]);
  const trust = {
    schema: TRUST_SCHEMA,
    freeze_record_sha256: sign(directory, "freeze"),
    role_public_keys: Object.fromEntries(RECORD_TYPES.map(role => [role,
      keys[role].publicKey.export({ type: "spki", format: "pem" })]))
  };
  const trustPath = path.join(root, folder + "-trust.json");
  fs.writeFileSync(trustPath, JSON.stringify(trust, null, 2) + "\n", { flag: "wx" });
  verifyFreeze(directory, trust);
  const raw = rawSimulatedBench(template, frozen.config, model);
  const rawBytes = Buffer.from(JSON.stringify(raw) + "\n");
  fs.writeFileSync(path.join(root, folder + "-raw.json"), rawBytes, { flag: "wx" });
  const derived = ingest(rawBytes, design, template.schedule, frozen.plan, frozen.config, model, times);
  for (const [name, data] of Object.entries(derived)) saveJson(directory, name, data);
  const digest = createManifest(directory, "acquisition", ACQUISITION);
  saveJson(directory, "acquisition_lineage", { ...template.acquisition_lineage,
    // The adversarial fixture tests a claim of lineage without independent attestation.
    kind: origin === EXTERNAL_CANDIDATE ? "independent_external_attested" : "separate_simulator_stream",
    calibration_source_id: frozen.source_id, acquisition_receipt_sha256: digest });
  saveJson(directory, "label_commitment", { label_sha256: digestRecord(template.labels) });
  saveJson(directory, "operational_panel", template.operational_panel);
  saveJson(directory, "leak_audit", template.leak_audit);
  sign(directory, "acquisition");
  for (const name of ["design", "calibration", "schedule", "predictions", "freeze.record",
    "observations_sealed", "label_commitment", "acquisition_lineage", "operational_panel",
    "leak_audit", "acquisition.record"]) {
    fs.copyFileSync(path.join(directory, name + ".json"), path.join(blind, name + ".json"));
  }
  const scored = blindCampaign(blind, trust);
  requireGate(scored.blockers.length === 0 && scored.receipt, "BLOCKED_BLIND_SCORING", scored);
  saveJson(directory, "blind_scores", scored.scores);
  saveJson(directory, "blind_receipt", scored.receipt);
  sign(directory, "score");
  saveJson(directory, "labels", template.labels);
  sign(directory, "unblind");
  sign(directory, "review", { decision: "authorize_protocol_review", rationale: "Internal signature test vector" });
  return { directory, trust, trustPath, rawBytes, ...frozen };
}

module.exports = { syntheticModel, specification, readTemplate, makeCampaign };
