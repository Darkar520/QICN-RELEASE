'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { clopperPearson, leakageNullFloor, adjudicateBlockDistinguishability,
  wholeBlockPermutation } = require('./lib/independent-block-inference');

const design = { gamma: 0.75, alphaCoverage: 0.02, alphaError: 0.02,
  leakModel: 'coupling', leakCap: 0, minimumCoverage: 0.75, margin: 0.1 };
const blocks = (labels, guesses, groups = labels.map(() => 'a')) => labels.map((label, i) =>
  ({ id: `block-${i}`, group: groups[i], label, guess: guesses[i] }));

test('binomial interval endpoints match closed forms and the middle binomial tail', () => {
  const alpha = 0.05;
  assert.deepEqual(clopperPearson(0, 0, alpha), { lower: 0, upper: 1 });
  const upperZero = 1 - (alpha / 2) ** 0.25;
  assert.ok(Math.abs(clopperPearson(0, 4, alpha).upper - upperZero) < 1e-13);
  assert.ok(Math.abs(clopperPearson(4, 4, alpha).lower - (1 - upperZero)) < 1e-13);
  const middle = clopperPearson(2, 4, alpha);
  assert.ok(Math.abs(1 - (1 - middle.lower) ** 4 - 4 * middle.lower * (1 - middle.lower) ** 3 -
    alpha / 2) < 1e-13);
  assert.ok(Math.abs(middle.lower + middle.upper - 1) < 1e-13);
  assert.throws(() => clopperPearson(5, 4, alpha), /counts/);
});

test('Paper X sharp leakage floors distinguish clean-stratum balance and label-dependent coupling', () => {
  assert.equal(leakageNullFloor(0.5, 0.125, 0.75, 'coupling'), 0.5);
  assert.equal(leakageNullFloor(0.5, 0.125, 0.75, 'clean'), 9 / 16);
});

test('the coverage and risk gate rejects abstention, guessing, and unjustified leakage budgets', () => {
  const labels = Array.from({ length: 64 }, (_, i) => i % 2);
  const perfect = adjudicateBlockDistinguishability(blocks(labels, labels), design);
  assert.equal(perfect.pass, true);
  assert.equal(perfect.alphaTotal, 0.04);
  assert.equal(adjudicateBlockDistinguishability(blocks(labels, labels), { ...design, leakCap: 0.49 }).pass, false);
  assert.equal(adjudicateBlockDistinguishability(blocks(labels, labels.map(() => 0)), design).pass, false);
  const abstained = adjudicateBlockDistinguishability(blocks(labels, labels.map(() => null)), design);
  assert.equal(abstained.pass, false);
  assert.equal(abstained.risk.estimate, 0.75);
  assert.deepEqual(abstained.conditionalError, { estimate: null, lower: 0, upper: 1 });
  assert.throws(() => adjudicateBlockDistinguishability(blocks(labels, labels),
    { ...design, leakAudit: { flagged: 0, blocks: 64, alpha: 0.01 } }), /exactly one/);
  const audited = adjudicateBlockDistinguishability(blocks(labels, labels),
    { ...design, leakCap: undefined, leakAudit: { flagged: 0, blocks: 64, alpha: 0.01 } });
  assert.equal(audited.alphaTotal, 0.05);
  assert.ok(audited.leakUpper > 0);
});

test('whole-block permutation includes ties, respects strata and counts abstentions once', () => {
  const paper = wholeBlockPermutation(blocks([1, 1, 0, 0], [1, 1, null, null]));
  assert.equal(paper.coveredErrors, 0);
  assert.equal(paper.tailNumerator, '1');
  assert.equal(paper.totalAssignments, '6');
  assert.ok(paper.pValueUpper >= 1 / 6 && paper.pValueUpper < 1 / 6 + 1e-15);
  const stratified = wholeBlockPermutation(blocks([1, 0, 0, 1, 0], [1, null, 0, 1, null], ['a', 'a', 'b', 'b', 'b']));
  assert.equal(stratified.tailNumerator, '1');
  assert.equal(stratified.totalAssignments, '6');
  assert.equal(wholeBlockPermutation(blocks([0, 1], [null, null])).pValueUpper, 1);
  const duplicate = { id: 'same', group: 'a', label: 0, guess: null };
  assert.throws(() => wholeBlockPermutation([duplicate, duplicate]), /duplicate/);
});
