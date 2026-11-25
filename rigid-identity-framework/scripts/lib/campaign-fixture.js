"use strict";

const crypto = require("node:crypto");
const { sha256 } = require("../external-session-zero-adjudicator-v30");
const { ARMS, PULSE_ARMS, computeBlindScores } = require("./campaign-cn3");
const { DRY_RUN, TRUST_SCHEMA, RECORD_TYPES, signArtifactChain, evaluatorFingerprint, writeJson } =
  require("./campaign-provenance");

const RETURN_GAIN = 1 / 128;
const SENSING_GAIN = 1 / 64;
const BETA = 1 / 4;
const NOISE_RHO = 5 / 8;
const PULSE = 1 / 4;
const SCORE_STEP = 2;
const N = 2048;
const CALIBRATION_SOURCE = "qicn-simulated-fit-domain-v1";
const RESERVE_SOURCE = "qicn-simulated-reserve-domain-v2";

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

function finiteBridgeModel() {
  // Explicit finite calibration projections. These have no automatic binding to I_*.
  const ids = ["I_per", "I_id", "I_cont", "I_diff", "I_int", "I_leg"];
  const states = [-1, 1].flatMap(sign => [-1, 1].map(tail => {
    const response = readout(pulseTrace(sign));
    return { id: "finite-" + sign + "-" + tail, observationId: "index-" + sign,
      latent: [Number(sign === 1), Number(tail === 1)],
      invariants: Object.fromEntries(ids.map((id, i) => [id, response[i]])), target: Number(sign === 1) };
  }));
  return { states, epsilon: Object.fromEntries(ids.map(id => [id, 0.0000001])),
    decision: { weights: Object.fromEntries(ids.map((id, i) => [id, Number(i === 0)])), threshold: 0.5 } };
}

function instrumentNoise(random) {
  let value = 0;
  const next = () => { value = NOISE_RHO * value + 0.014 * (2 * random() - 1); return value; };
  for (let i = 0; i < 32; i++) next();
  return Array.from({ length: 9 }, next);
}

function proxyInputs(sign, random) {
  return { history_free: random() < 0.14 ? -sign : sign,
    uncoupled: random() < 0.22 ? -sign : sign };
}

function fitRivals() {
  const calibrationBlocks = Array.from({ length: 256 }, (_, i) => {
    const sign = randomStream(CALIBRATION_SOURCE + ":assignment", i)() < 0.5 ? -1 : 1;
    const inputs = proxyInputs(sign, randomStream(CALIBRATION_SOURCE + ":covariates", i));
    const score = phaseReadout(pulseTrace(sign)[SCORE_STEP]) + instrumentNoise(randomStream(CALIBRATION_SOURCE + ":sensor", i))[SCORE_STEP];
    return { id: "cal-" + i, inputs, score };
  });
  const mean = rows => rows.reduce((sum, row) => sum + row.score, 0) / rows.length;
  const rivals = Object.fromEntries(["history_free", "uncoupled"].map(id => [id, {
    model: "calibrated_binary_conditional_mean",
    lookup: Object.fromEntries([-1, 1].map(key => [key, mean(calibrationBlocks.filter(block => block.inputs[id] === key))])),
    neutral: 0.5
  }]));
  return { schema: "qicn.campaign-calibration.v1", source_id: CALIBRATION_SOURCE,
    h: { coordinate: 0 }, rivals, calibration_mean: mean(calibrationBlocks), calibration_blocks: calibrationBlocks };
}

function prepareFixture(directory, { control = "", mutate = () => {}, alterTimes = () => {}, reviewDecision } = {}) {
  const calibration = fitRivals();
  const design = {
    schema: "qicn.campaign-design.v1", evidence_label: DRY_RUN,
    evaluator_sha256: evaluatorFingerprint(), instrument_role: "independent_simulated_sensor_stream",
    alpha: 0.05, minimum_margin: 0.004, minimum_pulse_contrast: 0.15,
    response_noise_sigma: 0.014 / Math.sqrt(3 * (1 - NOISE_RHO ** 2)), mi_ceiling: 0.8, tolerance_budget: 0.05,
    time_series: { kind: "independent_matched_blocks", ar1_within_block: true, rho: NOISE_RHO,
      time_points: 9, score_step: SCORE_STEP },
    pulse: { negative_equivalence_margin: 0.10, return_gain: RETURN_GAIN, sensing_gain: SENSING_GAIN,
      amplitude: PULSE, beta: BETA, path_tolerance: 1e-10, readout_phase_scale: 128 },
    assignment_risk: { gamma: 0.75, abstain_radius: 0.05, cut: 0.5, minimum_coverage: 0.80,
      margin: 0.10, permutation_alpha: 0.01, leak_model: "coupling", leak_cap: 0 },
    missingness: "quarantine_missing_or_out_of_schedule", stopping: "fixed_independent_block_count",
    rival_ids: Object.keys(calibration.rivals),
    cn3: { protocol: "bridge_cn3_extension_v1", independent_blocks: N, delta_base: 0.006, delta_drop: 0.006,
      delta_transplant: 0.006, specificity_margin: 0.38, cost_weight: 0.01 },
    bridge_model: finiteBridgeModel(), prefix_restriction_checks: prefixAudit(),
    types: { internal_perturbations: [{ id: "paired_pulse", metric: "turn" }],
      external_witnesses: [{ id: "simulated_extension_witness", origin: DRY_RUN }] },
    theorem_anchors: { H1: "thm:compact-polish-consistency", H2: "thm:variational-quantitative-noncollapse",
      H3: "thm:sigma-equivariant-tower-realization", H4: "thm:bridge-bidirectional-small-gain" }
  };
  const labels = { salt: crypto.randomBytes(32).toString("hex"), blocks: [] };
  const observations = [];
  const predictions = [];
  const schedule = [];
  for (let i = 0; i < N; i++) {
    const sign = randomStream(RESERVE_SOURCE + ":assignment", i)() < 0.5 ? -1 : 1;
    const originalInputs = proxyInputs(sign, randomStream(RESERVE_SOURCE + ":covariates", i));
    const block = { id: "holdout-" + i, assigned_class: Number(sign === 1), exchangeability_group: "all",
      donor_id: "donor-" + i, donor_history_sha256: sha256("donor-history:" + i), arms: [] };
    const noise = instrumentNoise(randomStream(RESERVE_SOURCE + ":sensor", i));
    for (const name of [...ARMS, ...PULSE_ARMS]) {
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
      const measured = readout(implemented);
      const measuredF = [f[0], ...measured.slice(1)];
      const sensor = implemented.map((state, j) => phaseReadout(state) + noise[j]);
      const inputs = Object.fromEntries(design.rival_ids.map(rival => [rival,
        erased || name === "no_pulse" ? 0 : donor ? -originalInputs[rival] : originalInputs[rival]]));
      const rivalPredictions = Object.fromEntries(design.rival_ids.map(rival => [rival,
        inputs[rival] === 0 ? calibration.rivals[rival].neutral : calibration.rivals[rival].lookup[inputs[rival]]]));
      observations.push({ id, f: measuredF, z_op: sensor[SCORE_STEP], serial_observations: sensor });
      predictions.push({ id, fitted_prediction: f[0], rival_predictions: rivalPredictions, rival_inputs: inputs,
        qicn_cost: 1, rival_costs: { history_free: 1, uncoupled: 1 }, serial_predictions: serialPredictions });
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
  const artifacts = { design, calibration, schedule, predictions, observations_sealed: observations, labels,
    acquisition_lineage: { kind: "separate_simulator_stream", calibration_source_id: CALIBRATION_SOURCE,
      reserve_source_id: RESERVE_SOURCE, instrument_id: "simulated-phase-sensor", labels_custody: "unblind",
      acquisition_receipt_sha256: sha256(`${RESERVE_SOURCE}:source-receipt:${N}`) } };
  mutate(artifacts);
  artifacts.blind_scores = computeBlindScores(observations, predictions,
    { ...design.time_series, h_coordinate: calibration.h.coordinate });
  artifacts.label_commitment = { label_sha256: sha256(labels) };
  for (const [name, data] of Object.entries(artifacts)) writeJson(directory, name + ".json", data);
  const roleKeys = Object.fromEntries(RECORD_TYPES.map(role => [role, crypto.generateKeyPairSync("ed25519")]));
  const keys = Object.fromEntries(RECORD_TYPES.map(role => [role, roleKeys[role].privateKey]));
  const rolePublicKeys = Object.fromEntries(RECORD_TYPES.map(role => [role, roleKeys[role].publicKey.export({ type: "spki", format: "pem" })]));
  const times = Object.fromEntries(RECORD_TYPES.map((role, i) => [role,
    new Date(Date.UTC(2026, 10, 24, 0, 0, i)).toISOString()]));
  alterTimes(times);
  const freezeAnchor = signArtifactChain(directory, { campaign_id: "qicn-frente-d-dry-run", origin: DRY_RUN },
    keys, times, reviewDecision);
  return { trust: { schema: TRUST_SCHEMA, role_public_keys: rolePublicKeys, freeze_record_sha256: freezeAnchor } };
}

module.exports = { prepareFixture, pulseTrace, tapeStep, prefixAudit };
