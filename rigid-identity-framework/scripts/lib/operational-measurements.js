"use strict";

const INVARIANT_IDS = Object.freeze(["I_per", "I_id", "I_cont", "I_diff", "I_int", "I_leg"]);
const BOUNDARY = "internal_dry_run_not_external_evidence";

function requireCondition(condition, message) {
  if (!condition) throw new TypeError(message);
}

function finite(value, name) {
  requireCondition(Number.isFinite(value), name + " must be finite");
  return value;
}

function unit(value, name) {
  finite(value, name);
  requireCondition(value >= 0 && value <= 1, name + " must be in [0,1]");
  return value;
}

function nonempty(values, name) {
  requireCondition(Array.isArray(values) && values.length > 0, name + " must be a nonempty array");
  return values;
}

function identifier(value, name) {
  requireCondition(typeof value === "string" && value.trim().length > 0, name + " must be a nonempty string");
  return value;
}

function table(values, keys, name) {
  requireCondition(values && typeof values === "object" && !Array.isArray(values)
    && Object.keys(values).length === keys.length && keys.every((key) => Object.hasOwn(values, key)),
  name + " must match the frozen key set");
  return keys.map((key) => values[key]);
}

function uniqueIds(ids, name) {
  const checked = nonempty(ids, name).map((id) => identifier(id, name));
  requireCondition(new Set(checked).size === checked.length, name + " contains duplicate IDs");
  return checked;
}

function clip(value, lo = 0, hi = 1) {
  return Math.max(lo, Math.min(hi, value));
}

function distance(left, right) {
  requireCondition(left.length === right.length && left.length > 0, "observable dimensions must agree");
  return left.reduce((max, value, i) => Math.max(max, Math.abs(value - right[i])), 0);
}

function vector(raw, dimension, name) {
  requireCondition(Array.isArray(raw) && raw.length === dimension, name + " dimension mismatch");
  return raw.map((value) => unit(value, name));
}

function trace(raw, design, name) {
  requireCondition(Array.isArray(raw) && raw.length === design.horizon + 1, name + " horizon mismatch");
  return raw.map((step) => vector(step, design.dimension, name));
}

function box(raw, design, name) {
  const lower = vector(raw?.lower, design.dimension, name + ".lower");
  const upper = vector(raw?.upper, design.dimension, name + ".upper");
  requireCondition(lower.every((l, i) => l <= upper[i]), name + " has inverted bounds");
  return { lower, upper };
}

function toBox(value, { lower, upper }) {
  return value.reduce((result, x, i) => Math.max(result, lower[i] - x, x - upper[i]), 0);
}

function supportClearance(value, { lower, upper }) {
  return clip(Math.min(...value.map((x, i) => Math.min(x - lower[i], upper[i] - x))));
}

function traceDistance(left, right) {
  return Math.max(...left.map((value, index) => distance(value, right[index])));
}

function ensureBinary(value, name) {
  requireCondition(value === 0 || value === 1, name + " must be 0 or 1");
  return value;
}

/**
 * Two-sided simultaneous Hoeffding intervals for fixed bounded scores.
 * Inputs are one aggregate per independently sampled block. The estimand
 * averages the block expectations, so identically distributed blocks are optional.
 */
function independentBlockInterval(values, { range = [0, 1], alpha, multiplicity = 1 }) {
  nonempty(values, "block scores");
  requireCondition(values.length >= 2, "at least two independently sampled blocks are required");
  requireCondition(Array.isArray(range) && range.length === 2, "range must have two endpoints");
  const [lower, upper] = range.map((value) => finite(value, "score range"));
  requireCondition(upper > lower && Number.isFinite(upper - lower), "bounded increasing range required");
  requireCondition(Number.isFinite(alpha) && alpha > 0 && alpha < 1, "alpha must lie in (0,1)");
  requireCondition(Number.isSafeInteger(multiplicity) && multiplicity > 0, "multiplicity must be a positive integer");
  let estimate = 0;
  for (const value of values) {
    requireCondition(Number.isFinite(value) && value >= lower && value <= upper, "score outside frozen range");
    estimate += value / values.length;
  }
  const samplingRadius = (upper - lower) * Math.sqrt((Math.log(2 * multiplicity) - Math.log(alpha)) / (2 * values.length));
  return {
    estimate, lower: Math.max(lower, estimate - samplingRadius),
    upper: Math.min(upper, estimate + samplingRadius), samplingRadius, blocks: values.length,
    method: "hoeffding_bonferroni_independent_blocks_arbitrary_within_block_dependence",
  };
}

function scoreLegibility(records, design) {
  const { cut, noiseRadius, quantizerCut } = design.legibility;
  const controls = nonempty(records, "legibility matched trials").map(({ expected, before, target, sham }) => {
    const cls = ensureBinary(expected, "legibility expected class");
    unit(before, "legibility before");
    for (const window of [target, sham]) {
      requireCondition(Array.isArray(window) && window.length === design.horizon + 1, "legibility window horizon mismatch");
      window.forEach((value) => unit(value, "legibility observation"));
    }
    return { cls, before, target, sham };
  });
  const rows = controls.flatMap(({ cls, before, target, sham }) => [
    [before, cls], ...target.map((x) => [x, 1 - cls]), ...sham.map((x) => [x, cls]),
  ]);
  const low = rows.filter((pair) => pair[1] === 0).map((pair) => pair[0]);
  const high = rows.filter((pair) => pair[1] === 1).map((pair) => pair[0]);
  const separation = Math.min(...high) - Math.max(...low);
  const signed = (x, cls, threshold = cut) => cls === 1 ? x - threshold : threshold - x;
  const L1 = clip(separation);
  const L2 = clip(Math.min(...rows.map(([x, cls]) => signed(x, cls))) - noiseRadius);
  const L3 = clip(Math.min(...controls.flatMap(({ cls, sham }) => sham.map((x) => signed(x, cls)))));
  const L4 = clip(Math.min(...controls.map(({ cls, target }) => signed(target[0], 1 - cls))));
  const L5 = clip(Math.min(...controls.map(({ cls, before, sham }) => Math.min(signed(before, cls), signed(sham[0], cls)))));
  const L6 = clip(Math.min(...rows.map(([x, cls]) => signed(x, cls, quantizerCut))));
  return { score: Math.min(L1, L2, L3, L4, L5, L6), clauses: { L1, L2, L3, L4, L5, L6 } };
}

function frozenDesign(raw) {
  requireCondition(raw && Number.isSafeInteger(raw.horizon) && raw.horizon > 0, "positive fixed horizon required");
  requireCondition(Number.isSafeInteger(raw.dimension) && raw.dimension > 0, "positive chart dimension required");
  requireCondition(raw.independence === "independent_blocks", "independent outer block contract required");
  const evaluationRegime = raw.evaluationRegime ?? "deterministic_panel";
  requireCondition(["deterministic_panel", "stochastic_blocks"].includes(evaluationRegime), "unknown evaluation regime");
  const safe = box(raw.safe, raw, "safe box");
  const collapse = nonempty(raw.collapse, "collapse boxes").map((entry) => box(entry, raw, "collapse box"));
  const nullSet = nonempty(raw.nullSet, "null boxes").map((entry) => box(entry, raw, "null box"));
  const identityAlternatives = uniqueIds(raw.identityAlternatives, "identity alternatives");
  const perturbations = uniqueIds(raw.perturbations, "persistence perturbations");
  const rivals = uniqueIds(raw.rivals, "rivals");
  const continuityTrials = uniqueIds(raw.continuityTrials, "continuity trials");
  const maximumStep = unit(raw.maximumStep, "maximum step");
  requireCondition(maximumStep > 0, "maximum step must be positive");
  const thresholds = table(raw.thresholds, INVARIANT_IDS, "thresholds").map((value) => unit(value, "decision threshold"));
  const instrumentRadius = unit(raw.instrumentRadius, "deterministic sup-norm instrument radius");
  const cut = unit(raw.legibility?.cut, "decoder cut");
  const quantizerCut = unit(raw.legibility?.quantizerCut, "quantizer cut");
  const noiseRadius = unit(raw.legibility?.noiseRadius, "required noise radius");
  requireCondition(cut > 0 && cut < 1 && quantizerCut > 0 && quantizerCut < 1 && noiseRadius > 0,
    "nondegenerate decoder, quantizer and noise envelope required");
  return { ...raw, safe, collapse, nullSet, identityAlternatives, perturbations, rivals, continuityTrials, maximumStep,
    thresholds, instrumentRadius, evaluationRegime, legibility: { cut, quantizerCut, noiseRadius } };
}

function scoreBlock(block, design) {
  const distToUnion = (x, boxes) => Math.min(...boxes.map((candidate) => toBox(x, candidate)));
  const allStates = table(block.persistence, design.perturbations, "persistence perturbations")
    .flatMap((path) => trace(path, design, "persistence"));
  const persistence = Math.min(...allStates.map((x) => Math.min(
    supportClearance(x, design.safe), distToUnion(x, design.collapse))));

  const identity = block.identity;
  const reference = trace(identity.reference, design, "identity reference");
  const own = traceDistance(reference, trace(identity.matched, design, "same-identity history"));
  const other = table(identity.alternatives, design.identityAlternatives, "identity alternatives")
    .map((alt) => traceDistance(reference, trace(alt, design, "identity alternative")));
  const identityScore = clip(Math.min(...other) - own);
  const continuityData = table(block.continuity, design.continuityTrials, "continuity trials");
  const jumps = continuityData.flatMap(({ states }) => {
    const path = trace(states, design, "continuity");
    return path.slice(1).map((x, i) => distance(x, path[i]));
  });
  const incompatibility = continuityData.some((entry) => {
    requireCondition(typeof entry.identityPreserved === "boolean" && typeof entry.incompatible === "boolean",
      "continuity needs predeclared identity preservation and regime compatibility labels");
    return entry.identityPreserved && entry.incompatible;
  });
  const continuation = incompatibility ? 0 : clip(design.maximumStep - Math.max(...jumps));

  const differentiation = block.differentiation;
  const left = trace(differentiation.left, design, "null challenge left");
  const right = trace(differentiation.right, design, "null challenge right");
  const nullExit = Math.min(Math.max(...left.map((x) => distToUnion(x, design.nullSet))),
    Math.max(...right.map((x) => distToUnion(x, design.nullSet))));
  const difference = Math.min(traceDistance(left, right), nullExit);

  const integration = block.integration;
  const actual = trace(integration.observed, design, "integration outcome");
  const modelLoss = traceDistance(actual, trace(integration.referencePrediction, design, "reference prediction"));
  const rivals = table(integration.rivalPredictions, design.rivals, "rival predictions");
  const signedRivalGap = Math.min(...rivals.map((prediction) =>
    traceDistance(actual, trace(prediction, design, "rival prediction")) - modelLoss));
  const legibility = scoreLegibility(block.legibility, design);
  return { scores: [persistence, identityScore, continuation, difference, clip(signedRivalGap), legibility.score],
    diagnostics: { incompatibility, signedRivalGap, legibility: legibility.clauses } };
}

/**
 * All quantities are in the frozen normalized chart. No support extrapolation.
 * The geometry coefficients are deterministic sup-norm sensitivity bounds.
 */
function evaluateMeasurements({ blocks, design, alpha }) {
  const frozen = frozenDesign(design);
  uniqueIds(nonempty(blocks, "measurement blocks").map((block) => block.id), "measurement blocks");
  const records = blocks.map((block) => scoreBlock(block, frozen));
  const coefficients = [1, 4, 2, 2, 4, 2];
  const panel = frozen.evaluationRegime === "deterministic_panel";
  const estimates = Object.fromEntries(INVARIANT_IDS.map((id, index) => {
    const scores = records.map((record) => record.scores[index]);
    const interval = independentBlockInterval(scores, { alpha, multiplicity: INVARIANT_IDS.length });
    const instrumentRadius = Math.min(1, coefficients[index] * frozen.instrumentRadius);
    const finitePanelMinimum = Math.min(...scores);
    const lower = Math.max(0, interval.lower - instrumentRadius);
    const upper = Math.min(1, interval.upper + instrumentRadius);
    const threshold = frozen.thresholds[index];
    // A hard violation in the declared finite panel defeats the corresponding witness.
    const finitePanelLower = Math.max(0, finitePanelMinimum - instrumentRadius);
    const finitePanelUpper = Math.min(1, finitePanelMinimum + instrumentRadius);
    const directFalsifier = id === "I_cont" && records.some((record) => record.diagnostics.incompatibility)
      || panel && id === "I_int" && records.some((record) =>
        record.diagnostics.signedRivalGap + Math.min(2, coefficients[index] * frozen.instrumentRadius) <= 0);
    const status = directFalsifier || (panel ? finitePanelUpper : upper) <= threshold
      ? "falsified_in_declared_scope"
      : (panel ? finitePanelLower : lower) > threshold ? "meets_operational_screen" : "inconclusive";
    return [id, { unit: "dimensionless_normalized_margin", threshold, estimate: interval.estimate,
      lower, upper, samplingRadius: interval.samplingRadius, instrumentRadius,
      finitePanelMinimum, finitePanelLower, finitePanelUpper, directFalsifier, status }];
  }));
  return { evidence_kind: BOUNDARY, external_support_certified: false, alpha, independentBlocks: records.length,
    evaluationRegime: frozen.evaluationRegime,
    assumptions: "independent outer blocks; frozen within-block trajectories, labels and design; deterministic sup-norm instrument bound",
    estimand: panel ? "minimum clean score on the fixed panel" : "average expected normalized block score",
    estimates, diagnostics: records.map((record, i) => ({ id: blocks[i].id, ...record.diagnostics })) };
}

function operationalCoordinates(block, design) {
  const { scores } = scoreBlock(block, frozenDesign(design));
  return Object.fromEntries(INVARIANT_IDS.map((id, i) => [id, scores[i]]));
}

// Convert binary64 to an integer in units of 2^-1074. Comparisons at the
// closed H2 boundary and strict H4 boundary then use exact dyadic arithmetic.
function dyadicInteger(value) {
  const bytes = new DataView(new ArrayBuffer(8));
  bytes.setFloat64(0, value);
  const bits = bytes.getBigUint64(0);
  const exponent = (bits >> 52n) & 2047n;
  const fractional = bits & ((1n << 52n) - 1n);
  const magnitude = exponent === 0n ? fractional : ((1n << 52n) + fractional) << (exponent - 1n);
  return (bits >> 63n) === 0n ? magnitude : -magnitude;
}

function exactDistance(left, right) {
  return left.reduce((maximum, value, i) => {
    const difference = value > right[i] ? value - right[i] : right[i] - value;
    return difference > maximum ? difference : maximum;
  }, 0n);
}

function dyadicReceipt(numerator, denominatorPowerOfTwo) {
  while (denominatorPowerOfTwo > 0 && numerator % 2n === 0n) {
    numerator /= 2n;
    denominatorPowerOfTwo -= 1;
  }
  return { numerator: String(numerator), denominatorPowerOfTwo };
}

/**
 * Enumerate the WHOLE declared finite latent carrier. Coordinates use d∞.
 * For a real-valued slice the midpoint achieves half its diameter, Paper IX.
 * Sampled carriers have a strictly weaker interpretation and belong elsewhere.
 */
function certifyFiniteBridge({ states, epsilon, decision }) {
  const all = nonempty(states, "complete finite carrier");
  requireCondition(all.length >= 2, "at least two distinct latent points required");
  uniqueIds(all.map((point) => point.id), "latent points");
  const dimension = nonempty(all[0].latent, "latent coordinates").length;
  const limits = table(epsilon, INVARIANT_IDS, "epsilon").map((value) => unit(value, "epsilon"));
  const weights = table(decision?.weights, INVARIANT_IDS, "decision weights").map((value) => finite(value, "decision weight"));
  const L_h = Math.max(...weights.map(Math.abs));
  requireCondition(L_h > 0, "decision cannot ignore all invariants");
  const threshold = finite(decision?.threshold, "decision threshold");
  const points = all.map((point) => {
    const latent = vector(point.latent, dimension, "latent");
    const invariantVector = table(point.invariants, INVARIANT_IDS, "latent invariants")
      .map((v) => unit(v, "latent invariant"));
    return { id: point.id, latent, invariantVector,
      exactLatent: latent.map(dyadicInteger), exactInvariants: invariantVector.map(dyadicInteger),
      observationId: identifier(point.observationId, "observation ID"),
      target: ensureBinary(point.target, "independently specified target") };
  });
  const fibers = new Map();
  const K = INVARIANT_IDS.map(() => ({ numerator: 0n, denominator: 1n, display: 0 }));
  let levelSetConstant = true;
  for (const [i, a] of points.entries()) {
    for (let iPrev = 0; iPrev < i; iPrev += 1) {
      const b = points[iPrev];
      const span = exactDistance(a.exactLatent, b.exactLatent);
      requireCondition(span > 0n, "duplicated latent point");
      for (const [j, coordinate] of a.exactInvariants.entries()) {
        const delta = coordinate > b.exactInvariants[j]
          ? coordinate - b.exactInvariants[j] : b.exactInvariants[j] - coordinate;
        if (delta * K[j].denominator > K[j].numerator * span) {
          K[j] = { numerator: delta, denominator: span,
            display: finite(Math.abs(a.invariantVector[j] - b.invariantVector[j]) / distance(a.latent, b.latent),
              "Lipschitz quotient") };
        }
      }
      if (distance(a.invariantVector, b.invariantVector) === 0 && a.target !== b.target) levelSetConstant = false;
    }
    if (!fibers.has(a.observationId)) fibers.set(a.observationId, []);
    fibers.get(a.observationId).push(a.invariantVector);
  }
  const constants = Object.fromEntries(INVARIANT_IDS.map((id, index) => {
    const limit = 2n * dyadicInteger(limits[index]);
    const midpoints = [...fibers].map(([observationId, values]) => {
      const coordinate = values.map((row) => row[index]);
      const lower = Math.min(...coordinate);
      const upper = Math.max(...coordinate);
      const exactLower = dyadicInteger(lower);
      const exactUpper = dyadicInteger(upper);
      const midpoint = lower + (upper - lower) / 2;
      const roundedDoubled = 2n * dyadicInteger(midpoint);
      return { observationId, lower, upper, midpoint, midpointExact: dyadicReceipt(exactLower + exactUpper, 1075),
        roundedMidpointMeetsBudget: (roundedDoubled - 2n * exactLower <= limit)
          && (2n * exactUpper - roundedDoubled <= limit) };
    });
    const omega_i = Math.max(...midpoints.map(({ lower, upper }) => upper - lower));
    const { numerator, denominator, display } = K[index];
    return [id, { K_i: display, K_iExact: { numerator: String(numerator), denominator: String(denominator) },
      omega_i, epsilon_i: limits[index], minimaxRadius: omega_i / 2,
      passes: midpoints.every(({ lower, upper }) => dyadicInteger(upper) - dyadicInteger(lower) <= limit), midpoints }];
  }));
  const h2ok = Object.values(constants).every(({ passes }) => passes);
  const epsilon_sum = limits.reduce((sum, value) => sum + value, 0);
  const exactWeights = weights.map(dyadicInteger);
  const exactThreshold = dyadicInteger(threshold) * dyadicInteger(1);
  const exactMargins = [];
  const margins = points.map((point) => {
    const exactScore = point.exactInvariants.reduce((sum, value, i) =>
      sum + value * exactWeights[i], -exactThreshold);
    exactMargins.push(point.target === 1 ? exactScore : -exactScore);
    const score = finite(point.invariantVector.reduce((total, value, i) => total + value * weights[i], 0)
      - threshold, "decision score");
    return { id: point.id, signedMargin: point.target === 1 ? score : -score };
  });
  const Delta_star = Math.min(...margins.map(({ signedMargin }) => signedMargin));
  const thresholdRealizesTarget = exactMargins.every((margin) => margin > 0n);
  const errorBudget = finite(L_h * epsilon_sum, "combined estimator error");
  const exactBudget = dyadicInteger(L_h) * limits.reduce((sum, value) => sum + dyadicInteger(value), 0n);
  return {
    evidence_kind: BOUNDARY, external_support_certified: false,
    h1: { ok: true, model: "complete_finite_metric_carrier_and_discrete_observation_image", points: points.length, fibers: fibers.size },
    h2: { ok: h2ok, constants, metric: "latent_linf_and_scalar_absolute_distance",
      roundedEstimatorMeetsBudget: Object.values(constants).every(({ midpoints }) =>
        midpoints.every(({ roundedMidpointMeetsBudget }) => roundedMidpointMeetsBudget)) },
    h3: { ok: levelSetConstant && thresholdRealizesTarget, levelSetConstant, thresholdRealizesTarget,
      scope: "finite target supplied separately, causal independence must be established by the campaign" },
    h4: { ok: exactMargins.every((margin) => margin > exactBudget), Delta_star, L_h, epsilon_sum, errorBudget,
      marginExcess: Delta_star - errorBudget, margins },
  };
}

module.exports = { INVARIANT_IDS, independentBlockInterval, evaluateMeasurements, operationalCoordinates, certifyFiniteBridge };
