"use strict";

const assert = require("node:assert/strict");
const { test } = require("node:test");
const { computeBlindScores } = require("./lib/campaign-cn3");
const { alphaAllocation } = require("./lib/campaign-v2-design");
const { fitScalarArx, forecastScalarArx } = require("./lib/campaign-arx");

test("the family budget closes over the inferential permutation gate", () => {
  const design = { alpha: 0.05, assignment_risk: { permutation_alpha: 0.006 }, alpha_allocation: {
    rivals: 0.01, cn3: 0.01, pulse: 0.01, measurements: 0.006, assignment_risk: 0.008, permutation: 0.006 } };
  assert.deepEqual(alphaAllocation(design), design.alpha_allocation);
  assert.throws(() => alphaAllocation({ ...design, assignment_risk: { permutation_alpha: 0.01 } }), /allocation/);
  assert.throws(() => alphaAllocation({ ...design, alpha_allocation: { ...design.alpha_allocation, cn3: 0.010001 } }), /allocation/);
});

test("forecast scoring allows a noisy observable and a different step and feature dimension", () => {
  const observation = { id: "a", f: [0.71, 0.82, 0.3], z_op: 0.72, serial_observations: [0.1, 0.72, 0.7] };
  const forecast = { id: "a", fitted_prediction: 0.8, rival_predictions: { first: 0.8, second: 0.7 }, rival_inputs: {},
    qicn_cost: 1, rival_costs: { first: 1, second: 1 }, serial_predictions: [0.1, 0.8, 0.7] };
  const design = { feature_length: 3, time_points: 3, score_step: 1, h_coordinate: 1, independent_sensor: true };
  const [scored] = computeBlindScores([observation], [forecast], design);
  assert.equal(scored.f[1], 0.82);
  assert.equal(scored.fitted_prediction, 0.8);
  assert.throws(() => computeBlindScores([observation], [forecast], { ...design, score_step: 2 }), /frozen/);
});

test("scalar ARX fits an independent drive and propagates its state beyond the stimulus", () => {
  const truth = { a: 0.52, b: 0.2 };
  const blocks = [[0, 1, 0, 0, -1], [0, -1, 0, 1, 0], [0, 0, 1, -1, 0]]
    .map(drive => ({ drive, serial: forecastScalarArx(truth, drive) }));
  const fitted = fitScalarArx(blocks);
  assert(Math.abs(fitted.a - truth.a) < 1e-6);
  assert(Math.abs(fitted.b - truth.b) < 1e-6);
  const response = forecastScalarArx(fitted, [0, 1, 0, 0]);
  assert(response[1] > response[2] && response[2] > response[3] && response[3] > 0.5);
});
