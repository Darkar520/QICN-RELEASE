"use strict";

/**
 * Portable Paso 4A Node statistical bridge.
 *
 * Reuses the repository's verified Refuerzo D inference primitives:
 *   - scripts/lib/operational-measurements.js (independentBlockInterval)
 *   - scripts/lib/independent-block-inference.js (clopperPearson)
 *
 * Always preserves external_support_certified: false.
 */

const fs = require("node:fs");
const path = require("node:path");
const { independentBlockInterval } = require("../lib/operational-measurements");
const { clopperPearson } = require("../lib/independent-block-inference");

function clip(value, lo, hi) {
  return Math.max(lo, Math.min(hi, value));
}

function evaluateContrasts(payload) {
  const { campaign_id, alpha_family, instrument_noise_nrmse, contrasts } = payload;
  if (!Array.isArray(contrasts) || contrasts.length === 0) {
    throw new TypeError("contrasts must be a nonempty array");
  }
  const alphaSum = contrasts.reduce((acc, c) => acc + Number(c.alpha), 0);
  if (alphaSum > alpha_family + 1e-12) {
    throw new RangeError(`Contrast alpha sum ${alphaSum} exceeds family budget ${alpha_family}`);
  }
  const noiseFloor = Number(instrument_noise_nrmse);
  if (!Number.isFinite(noiseFloor) || noiseFloor < 0) {
    throw new RangeError("instrument_noise_nrmse must be finite and nonnegative");
  }

  const results = {};
  for (const contrast of contrasts) {
    const { id, deltas, alpha, p_value_one_sided, range = [-1, 1] } = contrast;
    const clamped = deltas.map((x) => clip(Number(x), range[0], range[1]));
    const hoeffding = independentBlockInterval(clamped, {
      range,
      alpha,
      multiplicity: 1,
    });
    const lowerNetNoise = Math.max(range[0], hoeffding.lower - 2 * noiseFloor);
    const upperNetNoise = Math.min(range[1], hoeffding.upper + 2 * noiseFloor);
    const wins = deltas.filter((x) => x > 0).length;
    const winRate = clopperPearson(wins, deltas.length, alpha);

    const meanDelta = deltas.reduce((a, b) => a + b, 0) / deltas.length;
    const meetsNoiseCriterion = meanDelta > 2 * noiseFloor;
    const meetsSignTest = typeof p_value_one_sided === "number" && p_value_one_sided <= alpha;
    const meetsWinMajority = wins >= Math.ceil(0.75 * deltas.length);

    let verdict;
    if (meanDelta <= 0) {
      verdict = "FALSIFIED_IN_BENCHMARK_SCOPE";
    } else if (meetsSignTest && meetsNoiseCriterion && meetsWinMajority) {
      verdict = lowerNetNoise > 0
        ? "SUPPORTS_WITHIN_BENCHMARK_SCOPE_HOEFFDING_AND_EXACT_SIGN"
        : "SUPPORTS_WITHIN_BENCHMARK_SCOPE_EXACT_SIGN_HOEFFDING_UNDERPOWERED";
    } else {
      verdict = "INCONCLUSIVE_UNDERPOWERED_OR_NOISE_BOUNDED";
    }

    results[id] = {
      blocks: deltas.length,
      alpha,
      mean_delta: meanDelta,
      wins,
      win_rate_clopper_pearson: {
        estimate: wins / deltas.length,
        lower: winRate.lower,
        upper: winRate.upper,
      },
      hoeffding_independent_blocks: {
        ...hoeffding,
        noise_penalty_2eps: 2 * noiseFloor,
        lower_net_noise: lowerNetNoise,
        upper_net_noise: upperNetNoise,
      },
      p_value_one_sided,
      meets_sign_test: meetsSignTest,
      meets_2eps_noise_floor: meetsNoiseCriterion,
      meets_win_majority: meetsWinMajority,
      hoeffding_lower_net_noise_positive: lowerNetNoise > 0,
      verdict,
    };
  }

  return {
    schema: "qicn.paso4a-node-inference.v1",
    campaign_id,
    evidence_scope: "external_benchmark_empirical_evaluation_uncertified",
    external_support_certified: false,
    alpha_family,
    alpha_spent: alphaSum,
    instrument_noise_nrmse: noiseFloor,
    cn3_cable_cut_sham: "NOT_EXERCISED_IN_4A",
    contrasts: results,
  };
}

function main() {
  const args = process.argv.slice(2);
  const inIdx = args.indexOf("--input");
  const outIdx = args.indexOf("--output");
  if (inIdx < 0 || !args[inIdx + 1]) {
    throw new Error("Usage: node evaluate-paso4a-inference.cjs --input <in.json> [--output <out.json>]");
  }
  const inputPath = path.resolve(args[inIdx + 1]);
  const payload = JSON.parse(fs.readFileSync(inputPath, "utf8"));
  const result = evaluateContrasts(payload);
  const serialized = JSON.stringify(result, null, 2) + "\n";
  if (outIdx >= 0 && args[outIdx + 1]) {
    fs.writeFileSync(path.resolve(args[outIdx + 1]), serialized, "utf8");
  } else {
    process.stdout.write(serialized);
  }
}

if (require.main === module) {
  main();
}

module.exports = { evaluateContrasts };
