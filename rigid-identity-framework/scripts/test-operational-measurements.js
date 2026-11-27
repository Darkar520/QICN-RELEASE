"use strict";

const assert = require("node:assert/strict");
const {
  INVARIANT_IDS, evaluateMeasurements, certifyFiniteBridge, independentBlockInterval,
} = require("./lib/operational-measurements");

const entries = (f) => Object.fromEntries(INVARIANT_IDS.map((key) => [key, f(key)]));
const states = [0.125, 0.1875, 0.75, 0.8125].map((x, index) => ({
  id: "state-" + index,
  observationId: index < 2 ? "low" : "high",
  latent: [x],
  invariants: entries(() => x),
  target: index < 2 ? 0 : 1,
}));
const finite = {
  states, epsilon: entries(() => 0.03125), decision: { weights: entries(() => 1), threshold: 3 },
};

const certificate = certifyFiniteBridge(finite);
assert.equal(certificate.external_support_certified, false);
assert.equal(certificate.evidence_kind, "internal_dry_run_not_external_evidence");
assert(certificate.h1.ok && certificate.h2.ok && certificate.h3.ok && certificate.h4.ok);
assert.equal(certificate.h2.constants.I_id.K_i, 1);
assert.equal(certificate.h2.constants.I_id.omega_i, 0.0625);
assert.equal(certificate.h2.constants.I_id.midpoints[0].midpoint, 0.15625);
assert.equal(certificate.h4.Delta_star, 1.5);
assert.equal(certificate.h4.L_h, 1);
assert(!certifyFiniteBridge({ ...finite, epsilon: entries(() => 0.03) }).h2.ok);
assert(!certifyFiniteBridge({ ...finite, epsilon: entries(() => 0.25) }).h4.ok, "H4 equality fails");
const misclassified = structuredClone(finite);
misclassified.states[3].target = 0;
assert(!certifyFiniteBridge(misclassified).h4.ok, "one failed margin cannot disappear");
const nonfactorizing = structuredClone(finite);
nonfactorizing.states[3].invariants = nonfactorizing.states[0].invariants;
assert.equal(certifyFiniteBridge(nonfactorizing).h3.levelSetConstant, false);
const duplicate = structuredClone(finite);
duplicate.states[3].latent = duplicate.states[0].latent;
assert.throws(() => certifyFiniteBridge(duplicate), /duplicated latent point/);

// The real midpoint exists at the closed H2 boundary. Its rounded executable
// representative cannot always spend the same budget.
const halfUlpBelowOne = 2 ** -54;
const adjacent = structuredClone(finite);
adjacent.states[2].invariants.I_leg = 1 - 2 ** -53;
adjacent.states[3].invariants.I_leg = 1;
adjacent.states[0].invariants.I_leg = adjacent.states[1].invariants.I_leg;
adjacent.epsilon.I_leg = halfUlpBelowOne;
const adjacentCertificate = certifyFiniteBridge(adjacent);
assert(adjacentCertificate.h2.ok);
assert.equal(adjacentCertificate.h2.roundedEstimatorMeetsBudget, false);
assert.equal(adjacentCertificate.h2.constants.I_leg.midpoints[1].midpointExact.denominatorPowerOfTwo, 54);

const design = {
  horizon: 1, dimension: 1, safe: { lower: [0], upper: [1] },
  collapse: [{ lower: [0], upper: [0.05] }],
  nullSet: [{ lower: [0], upper: [0.1] }],
  perturbations: ["pulse", "sham"], identityAlternatives: ["other-identity"],
  continuityTrials: ["matched-pulse"], rivals: ["split-rival"],
  maximumStep: 0.5, independence: "independent_blocks",
  thresholds: entries(() => 0.1), instrumentRadius: 0.005,
  legibility: { cut: 0.5, quantizerCut: 0.5, noiseRadius: 0.02 },
};
const observations = {
  persistence: { pulse: [[0.5], [0.6]], sham: [[0.5], [0.5]] },
  identity: { reference: [[0.2], [0.22]], matched: [[0.22], [0.21]], alternatives: { "other-identity": [[0.7], [0.72]] } },
  continuity: { "matched-pulse": { states: [[0.4], [0.45]], identityPreserved: true, incompatible: false } },
  differentiation: { left: [[0.4], [0.45]], right: [[0.75], [0.75]] },
  integration: { observed: [[0.25], [0.2]], referencePrediction: [[0.25], [0.2]],
    rivalPredictions: { "split-rival": [[0.6], [0.65]] } },
  legibility: [{ expected: 0, before: 0.14, target: [0.87, 0.86], sham: [0.2, 0.19] }],
};
const blocks = Array.from({ length: 256 }, (_, index) => ({ id: "block-" + index, ...observations }));
const measured = evaluateMeasurements({ blocks, design, alpha: 0.05 });
for (const id of INVARIANT_IDS) assert.equal(measured.estimates[id].status, "meets_operational_screen");
assert.equal(measured.independentBlocks, 256);

function mutateFirst(change) {
  const first = structuredClone(blocks[0]);
  change(first);
  return evaluateMeasurements({ blocks: [first, ...blocks.slice(1)], design, alpha: 0.05 });
}

const controls = [
  ["I_per", (block) => { block.persistence.pulse[1] = [0]; }],
  ["I_id", (block) => { block.identity.alternatives["other-identity"] = block.identity.reference; }],
  ["I_cont", (block) => { block.continuity["matched-pulse"].incompatible = true; }],
  ["I_diff", (block) => { block.differentiation.right = block.differentiation.left; }],
  ["I_int", (block) => { block.integration.rivalPredictions["split-rival"] = block.integration.referencePrediction; }],
  ["I_leg", (block) => { block.legibility[0].sham[0] = 0.9; }],
];
for (const [id, change] of controls) {
  const report = mutateFirst(change);
  assert.equal(report.estimates[id].status, "falsified_in_declared_scope");
  assert.equal(report.estimates[id].finitePanelMinimum, 0);
}
assert.throws(() => evaluateMeasurements({ blocks: [blocks[0], blocks[0]], design, alpha: 0.05 }), /duplicate/);
assert.throws(() => evaluateMeasurements({ blocks, design: { ...design, independence: "iid_ticks" }, alpha: 0.05 }), /outer block/);
assert.throws(() => mutateFirst((block) => { delete block.persistence.sham; }), /frozen key set/);
assert.throws(() => mutateFirst((block) => { block.identity.reference = [[0.2]]; }), /horizon mismatch/);
const uncertainGap = structuredClone(observations);
uncertainGap.integration.observed = [[0], [0]];
uncertainGap.integration.referencePrediction = [[1], [1]];
uncertainGap.integration.rivalPredictions["split-rival"] = [[0], [0]];
const uncertainGapReport = evaluateMeasurements({ blocks: [{ id: "a", ...uncertainGap }, { id: "b", ...uncertainGap }],
  design: { ...design, instrumentRadius: 0.5 }, alpha: 0.05 });
assert.equal(uncertainGapReport.estimates.I_int.directFalsifier, false);
const bounded = independentBlockInterval([-1, 1, -0.5, 0.5], { range: [-1, 1], alpha: 0.05 });
assert.equal(bounded.estimate, 0);
assert(bounded.lower <= 0 && bounded.upper >= 0);
assert.throws(() => independentBlockInterval([0, 2], { alpha: 0.05 }), /frozen range/);
const isolatedIntegrationLoss = (block) => {
  block.integration.rivalPredictions["split-rival"] = block.integration.referencePrediction;
};
const tail = structuredClone(blocks[0]);
isolatedIntegrationLoss(tail);
const stochasticBlocks = [tail, ...blocks.slice(1)];
const stochastic = evaluateMeasurements({ blocks: stochasticBlocks, design: { ...design, evaluationRegime: "stochastic_blocks" }, alpha: 0.05 });
const deterministic = evaluateMeasurements({ blocks: stochasticBlocks, design: { ...design, evaluationRegime: "deterministic_panel" }, alpha: 0.05 });
assert.equal(stochastic.estimates.I_int.finitePanelMinimum, 0);
assert.equal(stochastic.estimates.I_int.directFalsifier, false);
assert.equal(stochastic.estimates.I_int.status, "meets_operational_screen");
assert.equal(deterministic.estimates.I_int.status, "falsified_in_declared_scope");
tail.continuity["matched-pulse"].incompatible = true;
assert.equal(evaluateMeasurements({ blocks: stochasticBlocks, design: { ...design, evaluationRegime: "stochastic_blocks" }, alpha: 0.05 })
  .estimates.I_cont.directFalsifier, true);
console.log("D1 operational measurement and finite bridge controls PASS; external_support_certified=false");
