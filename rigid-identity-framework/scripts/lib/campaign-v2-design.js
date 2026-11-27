"use strict";

const { exactKeys, isDigest, digestRecord } = require("./campaign-provenance");
const { fitScalarArx, forecastScalarArx } = require("./campaign-arx");

const FAMILIES = ["rivals", "cn3", "pulse", "measurements", "assignment_risk", "permutation"];

function alphaAllocation(design) {
  const allocation = design.alpha_allocation;
  const micros = value => value * 1e6;
  if (!exactKeys(allocation, FAMILIES) || !Number.isSafeInteger(micros(design.alpha))
      || !Object.values(allocation).every(value => Number.isSafeInteger(micros(value)) && value > 0)
      || Object.values(allocation).reduce((sum, value) => sum + micros(value), 0) > micros(design.alpha)
      || design.assignment_risk?.permutation_alpha !== allocation.permutation) {
    throw new RangeError("Invalid family alpha allocation, including the permutation gate");
  }
  return allocation;
}

function featureContract(design) {
  const channel = design.channels;
  if (!exactKeys(channel, ["unit", "feature_length", "h_coordinate", "legacy_coordinates", "instrument_model", "feature_radii"])
      || typeof channel.unit !== "string" || !channel.unit.trim()
      || !Number.isSafeInteger(channel.feature_length) || channel.feature_length < 1
      || !coordinate(channel.h_coordinate, channel.feature_length)
      || !Array.isArray(channel.legacy_coordinates) || channel.legacy_coordinates.length !== 6
      || !channel.legacy_coordinates.every(index => coordinate(index, channel.feature_length))
      || typeof channel.instrument_model !== "string" || !channel.instrument_model.trim()
      || !Array.isArray(channel.feature_radii) || channel.feature_radii.length !== channel.feature_length
      || !channel.feature_radii.every(radius => Number.isFinite(radius) && radius > 0 && radius <= 1)) {
    throw new TypeError("Invalid frozen observation channels");
  }
  return channel;
}

function coordinate(index, length) {
  return Number.isSafeInteger(index) && index >= 0 && index < length;
}

function forecastCommitment(rows, id) {
  return digestRecord(rows.map(row => [row.id, row.rival_predictions[id]]));
}

function validateRivalContracts(calibration, rivalIds) {
  const trainingHash = digestRecord(calibration.calibration_blocks);
  return rivalIds.every(id => {
    const contract = calibration.rivals[id];
    return exactKeys(contract, ["model", "fit_source_id", "fit_receipt", "fit_sha256", "forecast_sha256"])
      && typeof contract.model === "string" && contract.model.trim() && contract.fit_source_id === calibration.source_id
      && contract.fit_receipt && typeof contract.fit_receipt === "object" && !Array.isArray(contract.fit_receipt)
      && isDigest(contract.forecast_sha256) && digestRecord(contract.fit_receipt) === contract.fit_sha256
      && contract.fit_receipt.training_rows_sha256 === trainingHash;
  });
}

function replayDeclaredFits(calibration, rows, scoreStep) {
  for (const [id, contract] of Object.entries(calibration.rivals)) {
    if (contract.model !== "scalar_drive_arx") continue;
    try {
      const fitted = fitScalarArx(calibration.calibration_blocks);
      if (digestRecord(fitted) !== digestRecord(contract.fit_receipt.fit.coefficients)) return false;
      for (const row of rows) {
        const input = row.rival_inputs[id];
        if (!Array.isArray(input) || input.length !== row.serial_predictions.length || !input.every(Number.isFinite)
            || forecastScalarArx(fitted, input)[scoreStep] !== row.rival_predictions[id]) return false;
      }
    } catch {
      return false;
    }
  }
  return true;
}

function verifyLeakAudit(policy, audit, provenance, blocks, alpha) {
  if (policy.leak_cap === 0) return audit === null && policy.leak_audit_plan === null ? { leakCap: 0 } : null;
  const plan = policy.leak_audit_plan;
  const { calibration, acquisition_lineage: lineage } = provenance.artifacts;
  if (!exactKeys(plan, ["blocks", "detector_sha256"])
      || !Number.isSafeInteger(plan.blocks) || plan.blocks < 2 || !isDigest(plan.detector_sha256)
      || !exactKeys(audit, ["source_id", "detector_sha256", "rows"])
      || typeof audit.source_id !== "string" || !audit.source_id.trim()
      || [calibration.source_id, lineage.reserve_source_id].includes(audit.source_id)
      || audit.detector_sha256 !== plan.detector_sha256
      || !Array.isArray(audit.rows) || audit.rows.length !== plan.blocks) return null;
  const used = new Set([...calibration.calibration_blocks.map(row => row.id), ...blocks.flatMap(block =>
    [block.id, block.donor_id, ...block.arms.map(arm => arm.id)])]);
  let flagged = 0;
  for (const row of audit.rows) {
    if (!exactKeys(row, ["id", "flagged"]) || typeof row.id !== "string" || !row.id.trim()
        || used.has(row.id) || typeof row.flagged !== "boolean") return null;
    used.add(row.id);
    flagged += Number(row.flagged);
  }
  return { leakAudit: { blocks: plan.blocks, flagged, alpha } };
}

module.exports = { alphaAllocation, featureContract, coordinate, forecastCommitment, validateRivalContracts, replayDeclaredFits, verifyLeakAudit };
