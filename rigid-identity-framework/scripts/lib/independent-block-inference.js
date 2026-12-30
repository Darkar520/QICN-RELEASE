'use strict';

// Paper X, independent-block risk and coverage inference.
function openProbability(value, name) {
  if (!Number.isFinite(value) || value <= 0 || value >= 1) {
    throw new RangeError(`${name} must lie in (0, 1)`);
  }
}

function logBinomialLowerTail(k, n, p) {
  if (p === 0) return 0;
  if (p === 1) return k === n ? 0 : -Infinity;
  const logOdds = Math.log(p) - Math.log1p(-p);
  let logTerm = n * Math.log1p(-p);
  let maxLog = logTerm;
  let scaledSum = 1;
  for (let i = 1; i <= k; i++) {
    logTerm += Math.log(n - i + 1) - Math.log(i) + logOdds;
    if (logTerm > maxLog) {
      scaledSum = scaledSum * Math.exp(maxLog - logTerm) + 1;
      maxLog = logTerm;
    } else {
      scaledSum += Math.exp(logTerm - maxLog);
    }
  }
  return Math.min(0, maxLog + Math.log(scaledSum));
}

// Nonnegative binary64 values have the same order as their unsigned bits.
function bitsOf(x) {
  return new BigUint64Array(new Float64Array([x]).buffer)[0];
}

function floatOf(bits) {
  return new Float64Array(new BigUint64Array([bits]).buffer)[0];
}

// Exact numerator and denominator for binary64 in [0,1], including subnormals.
function dyadic(x) {
  const bits = bitsOf(x);
  const exponent = bits >> 52n;
  const fraction = bits & ((1n << 52n) - 1n);
  return exponent === 0n ? [fraction, 1n << 1074n] :
    [(1n << 52n) + fraction, 1n << (1075n - exponent)];
}

const EXACT_TRIALS = 2048;

// For lower endpoints reflect using integers: rounding 1-x again is unsafe.
// k < n. Compare P(Bin(n,p) <= k) to alpha/2, without rounding alpha/2.
function certified(x, k, n, alpha, lower) {
  const [m, d] = dyadic(x);
  const p = lower ? d - m : m;
  if (p === d) return true;
  const [a, b] = dyadic(alpha);
  const N = BigInt(n);
  if (n > EXACT_TRIALS) {
    // Hoeffding: exp(-2*(np-k)^2/n) <= exp(-s) <= 2^-s <= a/(2b).
    // b is a power of two. This conservative fallback bounds work for huge n.
    const s = BigInt(b.toString(2).length - a.toString(2).length + 1);
    const gap = N * p - BigInt(k) * d;
    return gap > 0n && 2n * gap * gap >= N * s * d * d;
  }
  // term_j = choose(n,j) p^j (d-p)^(n-j), with common denominator d^n.
  const q = d - p;
  let term = q ** N;
  let total = term;
  for (let j = 1n; j <= BigInt(k); j++) {
    term = term * (N - j + 1n) * p / (j * q); // exact division
    total += term;
  }
  return 2n * b * total <= a * d ** N;
}

// Search outward on the ULP lattice. Keep the certified side even when the
// floating-point proposal is many steps away (e.g. subnormal alpha).
function outward(x, k, n, alpha, lower) {
  if (k === n) return lower ? 0 : 1;
  const ok = bits => certified(floatOf(bits), k, n, alpha, lower);
  let bad = bitsOf(x);
  if (ok(bad)) return x;
  const edge = bitsOf(lower ? 0 : 1);
  let good = edge;
  if (n <= EXACT_TRIALS) {
    const next = bad + (lower ? -1n : 1n);
    if (ok(next)) return floatOf(next);
    bad = next;
  }
  while ((lower ? bad - good : good - bad) > 1n) {
    const mid = (bad + good) >> 1n;
    if (ok(mid)) good = mid;
    else bad = mid;
  }
  return floatOf(good);
}

function upperBinomialLimit(k, n, logTail) {
  if (n > EXACT_TRIALS) return k / n;
  if (k === n) return 1;
  let low = 0;
  let high = 1;
  for (let i = 0; i < 60; i++) {
    const mid = (low + high) / 2;
    if (mid === high || mid === low) break;
    if (logBinomialLowerTail(k, n, mid) > logTail) low = mid;
    else high = mid;
  }
  return high;
}

function clopperPearson(successes, trials, alpha) {
  openProbability(alpha, 'alpha');
  if (!Number.isSafeInteger(trials) || !Number.isSafeInteger(successes) ||
      successes < 0 || successes > trials) {
    throw new RangeError('require integer counts 0 <= successes <= trials');
  }
  const logTail = Math.log(alpha) - Math.LN2;
  return {
    lower: outward(1 - upperBinomialLimit(trials - successes, trials, logTail),
      trials - successes, trials, alpha, true),
    upper: outward(upperBinomialLimit(successes, trials, logTail), successes, trials, alpha, false),
  };
}

function scoreBlocks(blocks, requireGroups = false) {
  if (!Array.isArray(blocks) || blocks.length === 0) throw new TypeError('require held-out blocks');
  const ids = new Set();
  let covered = 0;
  let errors = 0;
  for (const block of blocks) {
    if (!block || typeof block.id !== 'string' || block.id.length === 0 || ids.has(block.id) ||
        ![0, 1].includes(block.label) || ![0, 1, null].includes(block.guess) ||
        (requireGroups && (typeof block.group !== 'string' || block.group.length === 0))) {
      throw new TypeError('invalid or duplicate held-out block');
    }
    ids.add(block.id);
    if (block.guess !== null) {
      covered++;
      if (block.guess !== block.label) errors++;
    }
  }
  return { covered, errors };
}

function leakageNullFloor(coverage, leakCap, gamma, model) {
  if (![coverage, leakCap, gamma].every(x => Number.isFinite(x) && x >= 0 && x <= 1) ||
      gamma < 0.5 || !['clean', 'coupling'].includes(model)) {
    throw new RangeError('invalid coverage, leak cap, abstention cost, or leakage model');
  }
  const coveredFloor = model === 'clean' ? (coverage - leakCap) / 2 : coverage / 2 - leakCap;
  return gamma * (1 - coverage) + Math.max(0, coveredFloor);
}

function adjudicateBlockDistinguishability(blocks, options) {
  const { gamma, alphaCoverage, alphaError, leakModel, leakCap, leakAudit,
    minimumCoverage, margin } = options;
  if (!Number.isFinite(minimumCoverage) || minimumCoverage <= 0 || minimumCoverage > 1 ||
      !Number.isFinite(margin) || margin <= 0 || margin > 1 ||
      (leakCap !== undefined) === (leakAudit !== undefined)) {
    throw new RangeError('require positive coverage and margin and exactly one source of the leak cap');
  }
  if (leakAudit !== undefined && (!leakAudit || !Number.isSafeInteger(leakAudit.blocks) || leakAudit.blocks <= 0)) {
    throw new RangeError('require a positive count of independent leak audit blocks');
  }
  const { covered, errors } = scoreBlocks(blocks);
  const n = blocks.length;
  const coverage = { estimate: covered / n, ...clopperPearson(covered, n, alphaCoverage) };
  const conditionalError = { estimate: covered ? errors / covered : null,
    ...clopperPearson(errors, covered, alphaError) };
  const leakUpper = leakAudit === undefined ? leakCap :
    clopperPearson(leakAudit.flagged, leakAudit.blocks, leakAudit.alpha).upper;
  const alphaTotal = alphaCoverage + alphaError + (leakAudit?.alpha ?? 0);
  if (alphaTotal >= 1) throw new RangeError('require simultaneous error budget below 1');
  const nullLower = leakageNullFloor(coverage.upper, leakUpper, gamma, leakModel);
  const riskCorners = [coverage.lower, coverage.upper].flatMap(c =>
    [conditionalError.lower, conditionalError.upper].map(e => gamma * (1 - c) + c * e));
  const risk = { estimate: (errors + gamma * (n - covered)) / n,
    lower: Math.min(...riskCorners), upper: Math.max(...riskCorners) };
  return {
    blocks: n, covered, coveredErrors: errors, coverage, conditionalError, risk,
    leakModel, leakUpper, nullLower, alphaTotal, minimumCoverage, margin,
    pass: coverage.lower >= minimumCoverage && risk.upper <= nullLower - margin,
  };
}

function choices(n) {
  const row = [1n];
  for (let k = 1; k <= n; k++) row.push(row[k - 1] * BigInt(n - k + 1) / BigInt(k));
  return row;
}

function groupErrorWeights(groups) {
  const [zeros, ones, abstentions, positiveLabels] = groups;
  const zeroChoices = choices(zeros);
  const oneChoices = choices(ones);
  const abstentionChoices = choices(abstentions);
  const weights = Array(zeros + ones + 1).fill(0n);
  for (let positiveOnZero = 0; positiveOnZero <= Math.min(zeros, positiveLabels); positiveOnZero++) {
    const remaining = positiveLabels - positiveOnZero;
    for (let positiveOnOne = Math.max(0, remaining - abstentions);
      positiveOnOne <= Math.min(ones, remaining); positiveOnOne++) {
      const errors = positiveOnZero + ones - positiveOnOne;
      weights[errors] += zeroChoices[positiveOnZero] * oneChoices[positiveOnOne] *
        abstentionChoices[remaining - positiveOnOne];
    }
  }
  return weights;
}

function wholeBlockPermutation(blocks) {
  const { errors } = scoreBlocks(blocks, true);
  const groups = new Map();
  for (const { group, label, guess } of blocks) {
    if (!groups.has(group)) groups.set(group, [0, 0, 0, 0]);
    const counts = groups.get(group);
    counts[guess === null ? 2 : guess]++;
    counts[3] += label;
  }
  let distribution = [1n];
  for (const counts of groups.values()) {
    const weights = groupErrorWeights(counts);
    const combined = Array(distribution.length + weights.length - 1).fill(0n);
    for (let i = 0; i < distribution.length; i++) {
      for (let j = 0; j < weights.length; j++) combined[i + j] += distribution[i] * weights[j];
    }
    distribution = combined;
  }
  const numerator = distribution.slice(0, errors + 1).reduce((a, b) => a + b, 0n);
  const denominator = distribution.reduce((a, b) => a + b, 0n);
  // Keep the exact rational available to consumers and round the display value up.
  const scale = 2n ** 52n;
  return {
    coveredErrors: errors,
    tailNumerator: numerator.toString(),
    totalAssignments: denominator.toString(),
    pValueUpper: Number((numerator * scale + denominator - 1n) / denominator) / Number(scale),
  };
}

module.exports = { clopperPearson, leakageNullFloor, adjudicateBlockDistinguishability, wholeBlockPermutation };
