"use strict";

const { digestRecord } = require("../lib/campaign-provenance");
const { analyze, requireGate } = require("./common.cjs");
const { FLAGS, validateSchedule } = require("./blind_bench.cjs");
const { validate } = require("./schema.cjs");

const FAMILIES = ["qicn", "m1", "m2"];
const blockIdentity = ({ id, preparation_sha256, content_sha256, donor_id }) =>
  ({ id, preparation_sha256, content_sha256, donor_id });
const memoryAnalysis = (operation, input) => analyze(operation, input, "memory_rivals.py");

function fitPayload(model, config, training, validation, forecastInput) {
  return { model, training, validation, forecast_input: forecastInput,
    window: config.rival_validation_window, fit_window: config.training_window, divisor: config.nrmse_divisor };
}

function fitMemory(model, config, training, validation, forecastInput) {
  const result = memoryAnalysis("fit", fitPayload(model, config, training, validation, forecastInput));
  const artifact = { schema: "qicn.paso4b.memory-rival-fit.v2", evidence_label: config.evidence_label,
    ...FLAGS, training, validation, forecast_input: forecastInput, fits: result.fits };
  validate("memory_rival_fit", artifact, 2);
  return { artifact, forecasts: result.forecasts };
}

function verifyMemoryContract(bundle) {
  const { memory_rival_fit: fitted, opaque_forecasts: forecasts, calibration_4b_plan: { specification: spec },
    plant_uncertainty_cert: { model }, eb_extension_config: config, execution_order: order } = bundle.artifacts;
  validate("memory_rival_fit", fitted, 2);
  const ids = validateSchedule(order, spec.reserve_manifest, bundle.mode);
  const pending = new Set(ids);
  requireGate(fitted.forecast_input.length === pending.size
    && fitted.forecast_input.every(row => pending.delete(row.id)
      && row.inputs.length === config.sample_times_s.length), "BLOCKED_FROZEN_PREDICTION");
  const traceCap = model.domain.input_radius.map(value => {
    const [numerator, denominator = "1"] = String(value).split("/");
    return Number(numerator) / Number(denominator);
  });
  const size = config.sample_times_s.length;
  const rows = [...fitted.training, ...fitted.validation].flatMap(block => block.rows);
  requireGate([...rows, ...fitted.forecast_input].every(row => row.inputs.length === size
    && row.initial_state.length === 6 && row.inputs.every(pair =>
      pair.length === 2 && pair.every((value, i) => Math.abs(value) <= traceCap[i]))
    && (row.observed === undefined || row.observed.length === size)),
  "BLOCKED_MEMORY_RIVAL_INPUTS");
  requireGate(digestRecord(fitted.training.map(blockIdentity)) === digestRecord(spec.training_manifest)
    && digestRecord(fitted.validation.map(blockIdentity)) === digestRecord(spec.rival_validation_manifest)
    && [...fitted.training, ...fitted.validation].every(block => digestRecord(block.rows) === block.content_sha256),
  "BLOCKED_CIRCULAR_PILOT_LEAKAGE");
  const reference = fitted.fits.qicn.budget;
  requireGate(FAMILIES.every(name => {
    const fit = fitted.fits[name];
    return fit.family === name && fit.budget.param_count === fit.coefficients.length
      && digestRecord(fit.budget) === digestRecord(reference);
  }), "BLOCKED_MEMORY_RIVAL_BUDGET");
  for (const name of ["m1", "m2"]) {
    const { radius_upper: radius, recurrence_norm: norm, validation: metrics } = fitted.fits[name];
    requireGate(radius >= 0 && radius < 1 && norm >= 0 && norm < 1 && metrics.variance_ratio >= 0.1
      && metrics.mean_loss < Math.min(metrics.calibration_mean_loss, metrics.arx_loss),
    "BLOCKED_WEAK_MEMORY_RIVAL", name);
  }
  const replay = fitMemory(model, config, fitted.training, fitted.validation, fitted.forecast_input);
  requireGate(FAMILIES.every(name => digestRecord(replay.artifact.fits[name].budget)
    === digestRecord(fitted.fits[name].budget)), "BLOCKED_MEMORY_RIVAL_BUDGET");
  requireGate(digestRecord(replay.artifact.fits) === digestRecord(fitted.fits),
    "BLOCKED_MEMORY_RIVAL_FIT_REPLAY");
  const committed = new Map(forecasts.rows.map(row => [row.id, row.predictions]));
  requireGate(FAMILIES.every(name => replay.forecasts[name].every(row => committed.has(row.id)
    && digestRecord(row.values) === digestRecord(committed.get(row.id)[name]))),
  "BLOCKED_MEMORY_RIVAL_FORECAST_REPLAY");
}

module.exports = { FAMILIES, blockIdentity, memoryAnalysis, fitMemory, verifyMemoryContract };
