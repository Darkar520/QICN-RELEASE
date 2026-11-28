"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { spawnSync } = require("node:child_process");
const { analyze, fileDigest, loadJson, requireGate, saveJson } = require("./common.cjs");
const { STRUCTURAL, buildPlanning, makeCampaignV2 } = require("./simulator_v2.cjs");
const { readChain, STANDALONE } = require("./custody.cjs");
const { FLAGS, openAssignment } = require("./blind_bench.cjs");
const { MEMORY, CONTRASTS, certifyV2, deriveContrastInput, evaluateV2 } = require("./bench_v2.cjs");

const python = process.env.QICN_4B_PYTHON || (process.platform === "win32" ? "python" : "python3");
const INCONCLUSIVE = "NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL";
const MATCHES = "RIVAL_MATCHES_OR_EXCEEDS_QICN";

function benchPython(operation, payload, output, freeze) {
  const args = ["-B", path.join(__dirname, "camino_a_bench.py"), operation, "--output", output];
  if (freeze) args.push("--freeze", freeze);
  const result = spawnSync(python, args, { input: JSON.stringify(payload), encoding: "utf8",
    maxBuffer: 32 * 1024 * 1024, env: { ...process.env, OPENBLAS_NUM_THREADS: "1", PYTHONUTF8: "1" } });
  requireGate(!result.error && result.stdout, "BLOCKED_CAMINO_A_ANALYZER", result.error?.message ?? result.stderr);
  const parsed = JSON.parse(result.stdout);
  requireGate(result.status === 0, parsed.verdict, parsed.detail);
  return parsed;
}

function ood(blocks) {
  return blocks.map((block, index) => ({
    ...block,
    arms: block.arms.map(arm => {
      const initial_state = arm.initial_state.map((x, i) =>
        arm.name !== "transplant" || i < 2 || i > 3 ? x : (i === 2 + index % 2 ? -x : x));
      const inputs = arm.inputs.map((u, t) => {
        if (t < 8 || t > 19) return u;
        const polarity = (-1) ** (index + Math.floor((t - 8) / 4));
        return u.map((x, axis) => polarity * (-1) ** axis * Math.abs(x));
      });
      return { ...arm, initial_state, inputs };
    })
  }));
}

function scenario(output, planning, fit, fitFile, shifted) {
  fs.mkdirSync(output);
  const forecastFolder = path.join(output, "trained-rival");
  const freezeHash = fit.sha256;
  const holdout = makeCampaignV2(output, {
    planning,
    ...(shifted ? { reserveStream: "reserve-camino-a-excitation-reversal", transformReserve: ood } : {}),
    beforeAcquisition: frozen => {
      const { artifacts, chronology } = frozen;
      const prediction = benchPython("forecast", { model: artifacts.plant_uncertainty_cert.model,
        forecast_input: artifacts.memory_rival_fit.forecast_input, freeze_sha256: freezeHash }, forecastFolder, fitFile);
      saveJson(output, "trained-forecast-before-acquisition", {
        ...FLAGS, fit_freeze_sha256: freezeHash, forecast_sha256: prediction.sha256,
        bench_freeze_sha256: chronology.freeze.signed_record_sha256 });
    }
  });
  const bundle = readChain(holdout.directory, holdout.trust);
  const { artifacts, chronology } = bundle;
  const before = loadJson(output, "trained-forecast-before-acquisition");
  const projected = loadJson(forecastFolder, "forecast");
  requireGate(before.bench_freeze_sha256 === chronology.freeze.signed_record_sha256 && before.fit_freeze_sha256 === freezeHash
    && before.forecast_sha256 === fileDigest(forecastFolder, "forecast") && projected.freeze_sha256 === freezeHash,
  "BLOCKED_CAMINO_A_FROZEN_REPLAY");
  const baseline = evaluateV2(holdout.directory, holdout.trust, holdout.rawBytes);
  const blocks = openAssignment(bundle);
  const { score_window: window, nrmse_divisor: divisor } = artifacts.eb_extension_config;
  const { calibration_4b_plan: plan, opaque_scores: scores } = artifacts;
  const maxLoss = Number(plan.specification.max_arm_loss);
  const forecast = new Map(projected.rows.map(row => [row.id, row.values]));
  const current = new Map(scores.rows.map(row => [row.id, row.losses]));
  const byBlock = blocks.map(block => {
    const arms = [...block.arms, block.intact_reference].map(arm => {
      const prediction = forecast.get(arm.id);
      const signal = arm.observation.serial_observations;
      requireGate(prediction?.length === signal.length && current.has(arm.id), "BLOCKED_FROZEN_PREDICTION");
      const rivalLoss = Math.sqrt(window.reduce((s, t) => s + (signal[t] - prediction[t]) ** 2, 0) / window.length) / divisor;
      requireGate(Number.isFinite(rivalLoss) && rivalLoss <= maxLoss, "BLOCKED_OUT_OF_FROZEN_SUPPORT", block.id);
      return {
        QICN: current.get(arm.id).qicn, R_gated: rivalLoss,
        M1: current.get(arm.id).m1, M2: current.get(arm.id).m2
      };
    });
    return Object.fromEntries(Object.keys(arms[0]).map(k => [k, arms.reduce((sum, item) => sum + item[k], 0) / arms.length]));
  });
  const comparative = deriveContrastInput(bundle, blocks);
  const gaps = byBlock.map(values => values.R_gated - values.QICN);
  comparative.contrasts.find(x => x.id === MEMORY).deltas = gaps;
  const intervals = analyze("infer", { ...comparative, plan });
  const result = intervals[MEMORY];
  const ranking = Object.fromEntries(Object.keys(byBlock[0]).map(k =>
    [k, byBlock.reduce((sum, item) => sum + item[k], 0) / plan.n_frozen]));
  const passed = result.passed && CONTRASTS.every(([name]) => intervals[name].passed);
  const receipt = {
    schema: "qicn.camino-a.trained-rival-bench.v1", ...FLAGS, regime: shifted ? "A-OOD" : "A", n_frozen: plan.n_frozen,
    evidence_label: shifted ? "synthetic_dry_run_reversal_diagnostic" : "synthetic_dry_run",
    score_window: window, mean_nrmse: ranking,
    verdict: passed ? "INTERNAL_DRY_RUN_DISTINCTIVE_VS_TRAINED_CLOSED_LOOP_RIVAL" : INCONCLUSIVE,
    raw_ranking: result.interval.mean <= 0 ? MATCHES : "QICN_LOWER_MEAN_NRMSE",
    qicn_won_blocks: gaps.filter(x => x > 0).length, rival_won_blocks: gaps.filter(x => x < 0).length,
    interval: result, existing_intervention_intervals: Object.fromEntries(CONTRASTS.map(([name]) => [name, intervals[name]])),
    baseline_verdict: baseline.receipt.verdict, retention: projected.stability.retention,
    forecast_sha256: before.forecast_sha256, trained_fit_sha256: fit.fit_sha256,
    signed_bench_head_sha256: bundle.signed_chain_head_sha256,
  };
  saveJson(output, "trained-rival-contrasts", comparative);
  saveJson(output, "receipt", receipt);
  return receipt;
}

function verifyGatedBench(output) {
  fs.mkdirSync(output);
  const planning = buildPlanning(STANDALONE, STRUCTURAL);
  const fitFolder = path.join(output, "trained-fit");
  const fit = benchPython("fit", { model: certifyV2(planning.model).model,
    training: planning.training, validation: planning.validation,
    fit_window: planning.config.training_window, diagnostic_window: planning.config.rival_validation_window,
    divisor: planning.config.nrmse_divisor }, fitFolder);
  const fitFile = path.join(fitFolder, "freeze.json");
  const A = scenario(path.join(output, "regime-A"), planning, fit, fitFile, false);
  const shifted = A.interval.passed ? null : scenario(path.join(output, "regime-A-OOD"), planning, fit, fitFile, true);
  const summary = { ...FLAGS, A, "A-OOD": shifted, fit_sha256: fit.sha256 };
  saveJson(output, "bench-summary", summary);
  return summary;
}

module.exports = { verifyGatedBench };
