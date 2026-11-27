"use strict";

const { stableJson } = require("../external-session-zero-adjudicator-v30");
const { exactKeys, isDigest } = require("./campaign-provenance");

const ARMS = ["sham", "erase", "transplant", "sham_off", "erase_off"];
const PULSE_ARMS = ["no_pulse", "feedback_off", "sensing_off"];
const finiteUnit = x => Number.isFinite(x) && x >= 0 && x <= 1;

function mean(values) {
  return values.reduce((sum, value) => sum + value, 0) / values.length;
}

// Weighted Hoeffding for independent blocks Y_i with prospectively known ranges.
// For fixed a,b in [0,1], (Y-a)^2-(Y-b)^2 spans width 2|a-b|.
function simultaneousInterval(values, widths, alpha, hypotheses) {
  if (!values.length || values.length !== widths.length || !values.every(Number.isFinite)
      || !widths.every(width => Number.isFinite(width) && width >= 0)) throw new RangeError("Invalid block score ranges");
  const estimate = mean(values);
  const halfWidth = Math.sqrt(Math.log(2 * hypotheses / alpha) *
    widths.reduce((sum, width) => sum + width ** 2, 0) / 2) / values.length;
  return { estimate, lower: estimate - halfWidth, upper: estimate + halfWidth };
}

function marginSample(record, rival, lambda) {
  const qicn = record.fitted_prediction;
  const alternative = record.rival_predictions[rival];
  return {
    value: (alternative - record.z_op) ** 2 - (qicn - record.z_op) ** 2
      + lambda * (record.rival_costs[rival] - record.qicn_cost),
    width: 2 * Math.abs(alternative - qicn)
  };
}

function evaluateCn3(blocks, design) {
  const { alpha, rival_ids: rivalIds, cn3 } = design;
  const validDesign = Number.isFinite(alpha) && alpha > 0 && alpha < 1
    && Number.isInteger(cn3?.independent_blocks) && cn3.independent_blocks >= 2
    && ["delta_base", "delta_drop", "delta_transplant", "cost_weight"].every(
      name => Number.isFinite(cn3[name]) && cn3[name] > 0)
    && ["specificity_margin"].every(name => Number.isFinite(cn3[name]) && cn3[name] > 0);
  if (!validDesign || !Array.isArray(blocks) || blocks.length !== cn3.independent_blocks) {
    return { pass: false, blockers: ["BLOCKED_CN3_DESIGN_OR_SAMPLE_SIZE"] };
  }
  const blockIds = new Set();
  const strings = ["physical_sha256", "future_input_sha256", "clock_randomness_sha256", "context_sha256"];
  for (const block of blocks) {
    if (typeof block.id !== "string" || !block.id || blockIds.has(block.id) || !block.donor_id
        || block.donor_id === block.id || ![0, 1].includes(block.assigned_class)
        || !isDigest(block.donor_history_sha256) || !Array.isArray(block.arms)
        || block.arms.length !== ARMS.length
        || !ARMS.every(name => block.arms.some(arm => arm.name === name))) {
      return { pass: false, blockers: ["BLOCKED_CN3_MATCHING"] };
    }
    blockIds.add(block.id);
    const sham = block.arms.find(arm => arm.name === "sham");
    const erasure = block.arms.find(arm => arm.name === "erase");
    for (const arm of block.arms) {
      const wantedHistory = arm.name === "transplant" ? block.donor_history_sha256
        : arm.name.startsWith("erase") ? erasure.history_sha256 : sham.history_sha256;
      if (strings.some(key => !isDigest(arm[key]) || arm[key] !== sham[key])
          || !isDigest(arm.history_sha256) || arm.history_sha256 !== wantedHistory
          || erasure.history_sha256 === sham.history_sha256
          || block.donor_history_sha256 === erasure.history_sha256 || block.donor_history_sha256 === sham.history_sha256
          || arm.plasticity !== (arm.name.endsWith("_off") ? "off" : "on")
          || !Array.isArray(arm.f) || arm.f.length !== (design.channels?.feature_length ?? 7) || !arm.f.every(finiteUnit)
          || !finiteUnit(arm.z_op) || !finiteUnit(arm.fitted_prediction)
          || !rivalIds.every(id => finiteUnit(arm.rival_predictions?.[id]))
          || !Number.isFinite(arm.qicn_cost) || arm.qicn_cost < 0
          || !rivalIds.every(id => arm.rival_costs?.[id] === arm.qicn_cost)) {
        return { pass: false, blockers: ["BLOCKED_CN3_MATCHING"] };
      }
    }
  }

  const armMargins = {};
  const contrasts = {
    erasure_drop: ["sham", "erase"], transplant_gain: ["transplant", "erase"],
    plasticity_off_erasure_drop: ["sham_off", "erase_off"]
  };
  const hypotheses = (ARMS.length + Object.keys(contrasts).length) * rivalIds.length + 1;
  for (const name of ARMS) {
    const byRival = Object.fromEntries(rivalIds.map(id => {
      const samples = blocks.map(block => marginSample(block.arms.find(arm => arm.name === name), id,
        cn3.cost_weight));
      return [id, simultaneousInterval(samples.map(sample => sample.value),
        samples.map(sample => sample.width), alpha, hypotheses)];
    }));
    const extrema = field => Math.min(...Object.values(byRival).map(interval => interval[field]));
    armMargins[name] = { estimate: extrema("estimate"), lower: extrema("lower"),
      upper: extrema("upper"), by_rival: byRival };
  }
  const paired = Object.fromEntries(Object.entries(contrasts).map(([contrast, [left, right]]) => {
    const byRival = Object.fromEntries(rivalIds.map(id => {
      const samples = blocks.map(block => {
        const a = marginSample(block.arms.find(arm => arm.name === left), id, cn3.cost_weight);
        const b = marginSample(block.arms.find(arm => arm.name === right), id, cn3.cost_weight);
        return { value: a.value - b.value, width: a.width + b.width };
      });
      return [id, simultaneousInterval(samples.map(sample => sample.value),
        samples.map(sample => sample.width), alpha, hypotheses)];
    }));
    // min_r A_r - min_r B_r is between the min and the max of paired differences.
    const separation = {
      estimate: armMargins[left].estimate - armMargins[right].estimate,
      lower: Math.max(armMargins[left].lower - armMargins[right].upper,
        Math.min(...Object.values(byRival).map(interval => interval.lower))),
      upper: Math.min(armMargins[left].upper - armMargins[right].lower,
        Math.max(...Object.values(byRival).map(interval => interval.upper))),
      by_rival: byRival
    };
    return [contrast, separation];
  }));
  const specificity = blocks.map(block => {
    const score = name => block.arms.find(arm => arm.name === name).z_op;
    return (score("sham") - score("erase")) - (score("sham_off") - score("erase_off"));
  });
  const difference = simultaneousInterval(specificity, specificity.map(() => 4), alpha, hypotheses);
  const specificityPass = difference.lower >= -cn3.specificity_margin
    && difference.upper <= cn3.specificity_margin;
  const pass = armMargins.sham.lower >= cn3.delta_base
    && paired.erasure_drop.lower >= cn3.delta_drop && paired.transplant_gain.lower >= cn3.delta_transplant
    && paired.plasticity_off_erasure_drop.lower >= cn3.delta_drop && specificityPass;
  const falsified = armMargins.sham.upper < cn3.delta_base
    || paired.erasure_drop.upper < cn3.delta_drop || paired.transplant_gain.upper < cn3.delta_transplant
    || paired.plasticity_off_erasure_drop.upper < cn3.delta_drop
    || difference.lower > cn3.specificity_margin || difference.upper < -cn3.specificity_margin;
  return {
    protocol: "bridge_cn3_extension_v1",
    pass,
    decision: pass ? "synthetic_criteria_met_or_external_candidate" : falsified ? "falsified_in_declared_scope" : "inconclusive",
    blockers: pass ? [] : ["BLOCKED_CN3_FALSIFICATION_OR_UNCERTAINTY"],
    arm_margins: armMargins,
    paired_contrasts: paired,
    signed_erasure_drop_lower: paired.erasure_drop.lower,
    signed_transplant_gain_lower: paired.transplant_gain.lower,
    plasticity_off_erasure_drop_lower: paired.plasticity_off_erasure_drop.lower,
    plasticity_interaction: difference,
    alpha, hypotheses,
    unit: "Independent matched five-arm block",
    loss: "Squared calibrated score error and common frozen capacity cost",
    historical_v1_cn3_erased_history: false
  };
}

function computeBlindScores(observations, predictions, { time_points: timePoints, score_step: scoreStep, h_coordinate: h,
  feature_length: featureLength = 7, independent_sensor: independentSensor = false }) {
  if (!Array.isArray(observations) || !Array.isArray(predictions)) throw new Error("Expected blind arrays");
  const predicted = new Map(predictions.map(record => [record.id, record]));
  if (predicted.size !== predictions.length || observations.length !== predictions.length
      || new Set(observations.map(record => record.id)).size !== observations.length) {
    throw new Error("Repeated or missing blind observation IDs");
  }
  return observations.map(record => {
    const model = predicted.get(record.id);
    if (!exactKeys(model, ["id", "fitted_prediction", "rival_predictions", "rival_inputs", "qicn_cost", "rival_costs", "serial_predictions"])
        || !exactKeys(record, ["id", "f", "z_op", "serial_observations"])
        || typeof record.id !== "string" || !record.id || !Array.isArray(record.f) || record.f.length !== featureLength
        || !record.f.every(finiteUnit) || !finiteUnit(model.fitted_prediction)
        || !finiteUnit(record.z_op) || (!independentSensor && record.f[h] !== model.fitted_prediction)
        || !Array.isArray(record.serial_observations) || record.serial_observations.length !== timePoints
        || !record.serial_observations.every(finiteUnit) || record.serial_observations[scoreStep] !== record.z_op
        || !Array.isArray(model.serial_predictions) || model.serial_predictions.length !== timePoints
        || !model.serial_predictions.every(finiteUnit) || model.serial_predictions[scoreStep] !== model.fitted_prediction
        || !Object.values(model.rival_predictions ?? {}).every(finiteUnit)) {
      throw new Error("Blind score or frozen h(F) does not match its input");
    }
    return { ...record, fitted_prediction: model.fitted_prediction,
      rival_predictions: model.rival_predictions, rival_inputs: model.rival_inputs,
      serial_predictions: model.serial_predictions,
      qicn_cost: model.qicn_cost, rival_costs: model.rival_costs };
  });
}

function sameBlindScores(artifact, recomputed) {
  return stableJson(artifact) === stableJson(recomputed);
}

module.exports = { ARMS, PULSE_ARMS, finiteUnit, simultaneousInterval, marginSample, evaluateCn3,
  computeBlindScores, sameBlindScores };
