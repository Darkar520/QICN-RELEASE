"use strict";

const crypto = require("node:crypto");
const { sha256 } = require("../external-session-zero-adjudicator-v30");
const { ARMS, PULSE_ARMS, computeBlindScores } = require("./campaign-cn3");
const { DESIGN_V2, DRY_RUN, TRUST_SCHEMA, RECORD_TYPES, blindReceipt, verifyBlindProvenance,
  writePhaseRecord, digestRecord, evaluatorFingerprint, writeJson } =
  require("./campaign-provenance");
const { INVARIANT_IDS, operationalCoordinates } = require("./operational-measurements");
const { forecastCommitment } = require("./campaign-v2-design");
const { fitScalarArx, forecastScalarArx } = require("./campaign-arx");

const RETURN_GAIN = 1 / 128;
const SENSING_GAIN = 1 / 64;
const BETA = 1 / 4;
const NOISE_RHO = 5 / 8;
const PULSE = 1 / 4;
const SCORE_STEP = 2;
const N = 2048;
const CALIBRATION_SOURCE = "qicn-simulated-fit-domain-v3";
const RESERVE_SOURCE = "qicn-simulated-reserve-domain-v3";
const AUDIT_SOURCE = "qicn-simulated-audit-domain-v3";
const PANEL_RADIUS = 1 / 32768;
const CHANNEL_RADII = [1/8192, 1/8192, 1/8192, 1/8192, 1/65536, 1/131072, 1/8192];
const coordinateMap = value => Object.fromEntries(INVARIANT_IDS.map(id => [id, value]));
const RID = ["history_free", "uncoupled", "scalar_arx"];
const detector = sha256("synthetic audit detects flagged coupling exposure from its independent generator");

// Domain-separated deterministic draws for reproducing the independent-block design.
function randomStream(domain, block) {
  let chunk;
  let offset = 32;
  let counter = 0;
  return () => {
    if (offset === 32) {
      chunk = crypto.createHash("sha256").update(`${domain}:${block}:${counter++}`).digest();
      offset = 0;
    }
    const number = chunk.readUInt32BE(offset);
    offset += 4;
    return (number + 0.5) / 4294967296;
  };
}

function tapeStep(prefix) {
  return [0, ...prefix.slice(0, -1)];
}

function prefixAudit() {
  let comparisons = 0;
  for (let number = 0; number < 64; number++) {
    const tape = Array.from({ length: 6 }, (_, i) => (number >> i) & 1);
    for (let length = 1; length < tape.length; length++) {
      const left = tapeStep(tape).slice(0, length);
      const right = tapeStep(tape.slice(0, length));
      if (!left.every((bit, i) => bit === right[i])) throw new Error("Prefix restriction check failed");
      comparisons++;
    }
  }
  return comparisons;
}

// First-axis, evaluation-off restriction of Paper IX's world-pulse proposition.
// Learning control changes an auxiliary retained quantity only after the primary window.
function pulseTrace(sign, { returnGain = RETURN_GAIN, sensingGain = SENSING_GAIN, amplitude = PULSE,
  plasticity = true, learningEnabledAt = 3 } = {}) {
  let current = { theta: 0, body: 0, world: 0, retained: 0, learned: 0 };
  const trace = [current];
  for (let t = 0; t < 8; t++) {
    const learn = plasticity && t >= learningEnabledAt;
    current = {
      theta: returnGain * sign * current.world,
      body: current.body / 8 + BETA * sign * current.world + sensingGain * Math.sin(2 * Math.PI * current.theta),
      world: current.world / 8 + BETA * sign * current.body + (t === 0 ? amplitude : 0),
      retained: current.retained / 2 + returnGain * current.body / 16,
      learned: current.learned + (learn ? current.body / 8 : 0)
    };
    trace.push(current);
  }
  return trace;
}

const phaseReadout = state => 0.5 + 128 * state.theta;
function readout(trace) {
  return [phaseReadout(trace[SCORE_STEP]), 0.5 + trace[1].world, 0.5 + trace[2].body,
    0.5 + trace[2].world, 0.5 + trace[3].body, 0.5 + trace[4].world,
    0.5 + trace[7].retained + trace[7].learned];
}

const measurementDesign = () => ({
  horizon: 1, dimension: 1, independence: "independent_blocks", evaluationRegime: "stochastic_blocks",
  safe: { lower: [0], upper: [1] }, collapse: [{ lower: [0], upper: [0] }], nullSet: [{ lower: [0], upper: [0] }],
  identityAlternatives: ["independent_stimulus"], perturbations: ["bounded_pulse"], rivals: ["frozen_calibrator"],
  continuityTrials: ["return"], maximumStep: 0.5, thresholds: coordinateMap(0.10), instrumentRadius: PANEL_RADIUS,
  legibility: { cut: 0.5, quantizerCut: 0.5, noiseRadius: 1 / 32 }
});

function panelBlock(id, sign, tail, random) {
  const s = 1 / 4 + sign / 16 + tail / 4096;
  const observe = x => x + (random ? PANEL_RADIUS * (2 * random() - 1) : 0);
  const path = (x, y = x) => [[observe(x)], [observe(y)]];
  const before = 0.5 - s - 1 / 32;
  const after = 0.5 + s + 1 / 32;
  return { id, persistence: { bounded_pulse: path(s) },
    identity: { reference: path(1 / 8), matched: path(1 / 8), alternatives: { independent_stimulus: path(1 / 8 + s) } },
    continuity: { return: { states: path(1 / 4, 3 / 4 - s), identityPreserved: true, incompatible: false } },
    differentiation: { left: path(3 / 8), right: path(3 / 8 + s) },
    integration: { observed: path(1 / 4), referencePrediction: [[1 / 4], [1 / 4]],
      rivalPredictions: { frozen_calibrator: [[1 / 4 + s], [1 / 4 + s]] } },
    legibility: [{ expected: 0, before: observe(before), target: [observe(after), observe(after)], sham: [observe(before), observe(before)] }] };
}

function finiteBridgeModel(design) {
  const states = [-1, 1].flatMap(sign => [-1, 1].map(tail => {
    return { id: "finite-" + sign + "-" + tail, observationId: "index-" + sign,
      latent: [Number(sign === 1), Number(tail === 1)],
      invariants: operationalCoordinates(panelBlock("nominal", sign, tail), design), target: Number(sign === 1) };
  }));
  return { states, epsilon: coordinateMap(1 / 2048), decision: { weights: coordinateMap(1), threshold: 1.5 } };
}

function instrumentNoise(random) {
  let value = 0;
  const next = () => { value = NOISE_RHO * value + 0.014 * (2 * random() - 1); return value; };
  for (let i = 0; i < 32; i++) next();
  return Array.from({ length: 9 }, next);
}

function proxyInputs(sign, random) {
  return { history_free: random() < 0.14 ? -sign : sign,
    uncoupled: random() < 0.22 ? -sign : sign, scalar_arx: random() < 0.19 ? -sign : sign };
}

const drive = sign => Array.from({ length: 9 }, (_, t) => t === SCORE_STEP ? sign : 0);

function fitRivals() {
  const calibrationBlocks = Array.from({ length: 256 }, (_, i) => {
    const sign = randomStream(CALIBRATION_SOURCE + ":assignment", i)() < 0.5 ? -1 : 1;
    const inputs = proxyInputs(sign, randomStream(CALIBRATION_SOURCE + ":covariates", i));
    const noise = instrumentNoise(randomStream(CALIBRATION_SOURCE + ":sensor", i));
    const serial = pulseTrace(sign).map((state, t) => phaseReadout(state) + noise[t]);
    return { id: "cal-" + i, inputs, score: serial[SCORE_STEP], serial, drive: drive(inputs.scalar_arx) };
  });
  const mean = rows => rows.reduce((sum, row) => sum + row.score, 0) / rows.length;
  const rivals = Object.fromEntries(["history_free", "uncoupled"].map(id => [id, {
    model: "calibrated_binary_conditional_mean",
    lookup: Object.fromEntries([-1, 1].map(key => [key, mean(calibrationBlocks.filter(block => block.inputs[id] === key))])),
    neutral: 0.5
  }]));
  rivals.scalar_arx = { model: "scalar_drive_arx", coefficients: fitScalarArx(calibrationBlocks) };
  return { schema: "qicn.campaign-calibration.v2", source_id: CALIBRATION_SOURCE,
    h: { coordinate: 0 }, rivals, calibration_mean: mean(calibrationBlocks), calibration_blocks: calibrationBlocks };
}

function prepareFixture(directory, { control = "", mutate = () => {}, alterTimes = () => {}, reviewDecision } = {}) {
  const calibration = fitRivals();
  const panelDesign = measurementDesign();
  const body = SENSING_GAIN * Math.sin(2 * Math.PI * RETURN_GAIN * PULSE);
  const path = (id, coordinate, orientation, expected, support) => ({ id, coordinate, orientation, expected, support,
    unit: "normalized port score", bias_budget: 0, equivalence_margin: expected / 2 });
  const origin = control === "external_without_attestation" ? "external_candidate_unverified" : DRY_RUN;
  const design = {
    schema: DESIGN_V2, evidence_label: origin,
    evaluator_sha256: evaluatorFingerprint(), instrument_role: "independent_simulated_sensor_stream",
    alpha: 0.05, minimum_margin: 0.004, minimum_pulse_contrast: 0.15,
    alpha_allocation: { rivals: 0.010, cn3: 0.010, pulse: 0.010, measurements: 0.006, assignment_risk: 0.008, permutation: 0.006 },
    channels: { unit: "normalized phase-score", feature_length: 7, h_coordinate: 0, legacy_coordinates: [0,1,2,3,4,5],
      instrument_model: "independent uniform channel error bounded by feature_radii", feature_radii: CHANNEL_RADII },
    response_noise_sigma: 0.014 / Math.sqrt(3 * (1 - NOISE_RHO ** 2)), mi_ceiling: 0.8, tolerance_budget: 0.05,
    time_series: { kind: "independent_matched_blocks", ar1_within_block: true, rho: NOISE_RHO,
      time_points: 9, score_step: SCORE_STEP, innovation_distribution: "uniform_centered", innovation_radius: 0.014 },
    pulse: { negative_equivalence_margin: 0.10, return_gain: RETURN_GAIN, sensing_gain: SENSING_GAIN,
      amplitude: PULSE, beta: BETA, readout_phase_scale: 128,
      paths: [path("body", 4, "assigned_sign", body, 1 / 2048), path("world", 5, "unsigned", BETA * body, 1 / 8192)] },
    assignment_risk: { gamma: 0.75, abstain_radius: 0.05, cut: 0.5, minimum_coverage: 0.80,
      margin: 0.10, permutation_alpha: 0.006, leak_model: "coupling", leak_cap: 0.03,
      leak_audit_plan: { blocks: 512, detector_sha256: detector } },
    missingness: "quarantine_missing_or_out_of_schedule", stopping: "fixed_independent_block_count",
    rival_ids: RID,
    cn3: { protocol: "bridge_cn3_extension_v1", independent_blocks: N, delta_base: 0.006, delta_drop: 0.006,
      delta_transplant: 0.006, specificity_margin: 0.38, cost_weight: 0.01 },
    measurement_design: panelDesign, bridge_model: finiteBridgeModel(panelDesign), prefix_restriction_checks: prefixAudit(),
    types: { internal_perturbations: [{ id: "paired_pulse", metric: "turn" }],
      external_witnesses: [{ id: "simulated_extension_witness", origin }] },
    theorem_anchors: { H1: "thm:compact-polish-consistency", H2: "thm:variational-quantitative-noncollapse",
      H3: "thm:sigma-equivariant-tower-realization", H4: "thm:bridge-bidirectional-small-gain" }
  };
  const labels = { salt: crypto.randomBytes(32).toString("hex"), blocks: [] };
  const observations = [];
  const predictions = [];
  const schedule = [];
  const operational = [];
  for (let i = 0; i < N; i++) {
    const sign = randomStream(RESERVE_SOURCE + ":assignment", i)() < 0.5 ? -1 : 1;
    const originalInputs = proxyInputs(sign, randomStream(RESERVE_SOURCE + ":covariates", i));
    const block = { id: "holdout-" + i, assigned_class: Number(sign === 1), exchangeability_group: "all",
      donor_id: "donor-" + i, donor_history_sha256: sha256("donor-history:" + i), arms: [] };
    const tail = randomStream(RESERVE_SOURCE + ":tail", i)() < 0.5 ? -1 : 1;
    operational.push(panelBlock(block.id, sign, tail, randomStream(RESERVE_SOURCE + ":panel-sensor", i)));
    for (const name of [...ARMS, ...PULSE_ARMS]) {
      const noise = instrumentNoise(randomStream(RESERVE_SOURCE + ":phase-instrument:" + name, i));
      const id = sha256(`${RESERVE_SOURCE}:opaque-id:${i}:${name}`).slice(0, 24);
      const erased = name.startsWith("erase");
      const donor = name === "transplant";
      const learning = !["sham_off", "erase_off"].includes(name);
      const options = { returnGain: name === "feedback_off" ? 0 : RETURN_GAIN,
        sensingGain: name === "sensing_off" ? 0 : SENSING_GAIN,
        amplitude: name === "no_pulse" ? 0 : PULSE, plasticity: learning };
      const armSign = erased ? 0 : donor ? -sign : sign;
      const forecast = pulseTrace(armSign, options);
      const implemented = pulseTrace(armSign, {
        ...options,
        returnGain: control === "zero_feedback" ? 0 : options.returnGain,
        sensingGain: control === "zero_sensing" ? 0 : options.sensingGain
      });
      const serialPredictions = forecast.map(phaseReadout);
      const f = readout(forecast);
      const sensorDraw = randomStream(RESERVE_SOURCE + ":feature-instrument:" + name, i);
      const measuredF = readout(implemented).map((value, channel) => value + CHANNEL_RADII[channel] * (2 * sensorDraw() - 1));
      const sensor = implemented.map((state, j) => phaseReadout(state) + noise[j]);
      const inputs = Object.fromEntries(design.rival_ids.map(rival => [rival,
        erased || name === "no_pulse" ? 0 : donor ? -originalInputs[rival] : originalInputs[rival]]));
      const rivalPredictions = Object.fromEntries(design.rival_ids.map(rival => [rival,
        rival === "scalar_arx" ? forecastScalarArx(calibration.rivals[rival].coefficients, drive(inputs[rival]))[SCORE_STEP]
          : inputs[rival] === 0 ? calibration.rivals[rival].neutral : calibration.rivals[rival].lookup[inputs[rival]]]));
      observations.push({ id, f: measuredF, z_op: sensor[SCORE_STEP], serial_observations: sensor });
      inputs.scalar_arx = drive(inputs.scalar_arx);
      predictions.push({ id, fitted_prediction: f[0], rival_predictions: rivalPredictions, rival_inputs: inputs,
        qicn_cost: 1, rival_costs: Object.fromEntries(RID.map(rival => [rival, 1])), serial_predictions: serialPredictions });
      schedule.push({ id, unit: "normalized phase-score" });
      block.arms.push({ id, name, plasticity: learning ? "on" : "off",
        physical_sha256: sha256("baseline-nodal:" + i),
        future_input_sha256: sha256((name === "no_pulse" ? "zero-input:" : "matched-pulse:") + i),
        context_sha256: sha256("matched-context:" + i), clock_randomness_sha256: sha256("shared-clock:" + i),
        history_sha256: donor ? block.donor_history_sha256 : sha256((erased ? "history-reset:" : "matured-history:") + i) });
    }
    labels.blocks.push(block);
  }
  observations.sort((a, b) => a.id.localeCompare(b.id));
  predictions.sort((a, b) => a.id.localeCompare(b.id));
  schedule.sort((a, b) => a.id.localeCompare(b.id));
  calibration.rivals = Object.fromEntries(RID.map(id => {
    const fit = calibration.rivals[id];
    const fitReceipt = { fit, training_rows_sha256: digestRecord(calibration.calibration_blocks) };
    return [id, { model: fit.model, fit_source_id: CALIBRATION_SOURCE, fit_receipt: fitReceipt,
      fit_sha256: digestRecord(fitReceipt), forecast_sha256: forecastCommitment(predictions, id) }];
  }));
  const artifacts = { design, calibration, schedule, predictions, observations_sealed: observations, labels,
    operational_panel: operational, leak_audit: { source_id: AUDIT_SOURCE, detector_sha256: detector,
      rows: Array.from({ length: 512 }, (_, i) => ({ id: `leak-audit-${i}`, flagged: randomStream(AUDIT_SOURCE, i)() < 1/256 })) },
    acquisition_lineage: { kind: origin === DRY_RUN ? "separate_simulator_stream" : "independent_external_attested", calibration_source_id: CALIBRATION_SOURCE,
      reserve_source_id: RESERVE_SOURCE, instrument_id: "simulated-phase-sensor", labels_custody: "unblind",
      acquisition_receipt_sha256: sha256(`${RESERVE_SOURCE}:source-receipt:${N}`) } };
  if (control === "zero_leak") {
    design.assignment_risk.leak_cap = 0;
    design.assignment_risk.leak_audit_plan = null;
    artifacts.leak_audit = null;
  }
  mutate(artifacts);
  artifacts.blind_scores = computeBlindScores(observations, predictions,
    { ...design.time_series, h_coordinate: calibration.h.coordinate, feature_length: design.channels.feature_length, independent_sensor: true });
  artifacts.label_commitment = { label_sha256: sha256(labels) };
  for (const [name, data] of Object.entries(artifacts)) {
    if (name !== "labels") writeJson(directory, name + ".json", data);
  }
  const roleKeys = Object.fromEntries(RECORD_TYPES.map(role => [role, crypto.generateKeyPairSync("ed25519")]));
  const keys = Object.fromEntries(RECORD_TYPES.map(role => [role, roleKeys[role].privateKey]));
  const rolePublicKeys = Object.fromEntries(RECORD_TYPES.map(role => [role, roleKeys[role].publicKey.export({ type: "spki", format: "pem" })]));
  const times = Object.fromEntries(RECORD_TYPES.map((role, i) => [role,
    new Date(Date.UTC(2026, 10, 24, 0, 0, i)).toISOString()]));
  alterTimes(times);
  const fields = { campaign_id: "qicn-frente-d-refuerzo-dry-run", origin };
  const freezeAnchor = writePhaseRecord(directory, "freeze", keys.freeze, fields, undefined, times.freeze);
  const trust = { schema: TRUST_SCHEMA, role_public_keys: rolePublicKeys, freeze_record_sha256: freezeAnchor };
  writePhaseRecord(directory, "acquisition", keys.acquisition, fields, undefined, times.acquisition);
  const custody = verifyBlindProvenance(directory, trust);
  writeJson(directory, "blind_receipt.json", custody.blockers.length ? null : blindReceipt(custody, artifacts.blind_scores));
  writePhaseRecord(directory, "score", keys.score, fields, undefined, times.score);
  writeJson(directory, "labels.json", labels);
  writePhaseRecord(directory, "unblind", keys.unblind, fields, undefined, times.unblind);
  writePhaseRecord(directory, "review", keys.review, fields,
    { decision: reviewDecision ?? "authorize_protocol_review", rationale: "Internal signature test vector" }, times.review);
  return { trust };
}

module.exports = { prepareFixture, pulseTrace, tapeStep, prefixAudit };
