#!/usr/bin/env node
"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { DRY_RUN, FILES_V2, evaluatorFingerprint, writeJson, writePhaseRecord } = require("./lib/campaign-provenance");
const { prepareFixture } = require("./lib/campaign-fixture");
const { blindCampaign, evaluateCampaign } = require("./lib/external-campaign-kit");

function replaceScore(observation, score) {
  observation.z_op = score;
  observation.serial_observations[2] = score;
}

function mapRows(artifacts) {
  const observations = new Map(artifacts.observations_sealed.map(row => [row.id, row]));
  const predictions = new Map(artifacts.predictions.map(row => [row.id, row]));
  return { observations, predictions };
}

function shamRows(artifacts) {
  const { predictions, observations } = mapRows(artifacts);
  return artifacts.labels.blocks.map(block => {
    const id = block.arms.find(arm => arm.name === "sham").id;
    return { observed: observations.get(id), forecast: predictions.get(id) };
  });
}

function controls() {
  return [
    ["affine_leakage", "BLOCKED_AFFINE_LEAKAGE", { mutate(artifacts) {
      for (const { observed, forecast } of shamRows(artifacts)) replaceScore(observed, 0.01 + 0.98 * forecast.fitted_prediction);
    } }],
    ["miller_madow_leakage", "BLOCKED_MI_LEAKAGE_MILLER_MADOW", { mutate(artifacts) {
      for (const [i, { observed, forecast }] of shamRows(artifacts).entries()) {
        observed.f[0] = forecast.fitted_prediction = 0.1 + 0.8 * (((i * 157) % 641) / 640);
        forecast.serial_predictions[2] = forecast.fitted_prediction;
        replaceScore(observed, forecast.fitted_prediction + (i % 2 ? 0.007 : -0.007));
      }
    } }],
    ["straw_man", "BLOCKED_STRAW_MAN_RIVAL", { mutate({ predictions }) {
      for (const row of predictions) for (const id of Object.keys(row.rival_predictions)) {
        row.rival_predictions[id] = 1 - row.fitted_prediction;
      }
    } }],
    ["low_variance_rival", "BLOCKED_STRAW_MAN_RIVAL_VARIANCE", { mutate({ predictions }) {
      for (const row of predictions) for (const id of Object.keys(row.rival_predictions)) {
        row.rival_predictions[id] = 0.5;
      }
    } }],
    ["unmodeled_ar1", "BLOCKED_TEMPORAL_DEPENDENCE_STRICT", { mutate({ design }) {
      design.time_series.ar1_within_block = false;
    } }],
    ["serial_between_blocks", "BLOCKED_TEMPORAL_DEPENDENCE_STRICT", { mutate(artifacts) {
      for (const [i, { observed, forecast }] of shamRows(artifacts).entries()) {
        replaceScore(observed, forecast.fitted_prediction + 0.04 * Math.sin(i / 32));
      }
    } }],
    ["type_confusion", "BLOCKED_TYPE_CONFUSION", { mutate({ design }) {
      design.types.external_witnesses[0].id = design.types.internal_perturbations[0].id;
    } }],
    ["missing_witness_type", "BLOCKED_TYPE_CONFUSION", { mutate({ design }) {
      design.types.external_witnesses = [];
    } }],
    ["circular_fitting", "BLOCKED_CIRCULAR_CALIBRATION", { mutate({ calibration, labels }) {
      calibration.calibration_blocks[0].id = labels.blocks[0].id;
    } }],
    ["h2_fiber_oscillation", "BLOCKED_ESTIMATOR_UNVERIFIED", { mutate({ design }) {
      design.bridge_model.states[0].invariants.I_int += 0.05;
    } }],
    ["h4_insufficient_margin", "BLOCKED_ESTIMATOR_UNVERIFIED", { mutate({ design }) {
      design.bridge_model.epsilon.I_per = 0.8;
    } }],
    ["complexity_without_identity", "BLOCKED_BRIDGE_HYPOTHESES_UNVERIFIED", { mutate({ design }) {
      const { states } = design.bridge_model;
      for (const [i, point] of states.entries()) {
        point.observationId = `complex-tail-${i % 2}`;
        point.invariants = { ...states[i % 2].invariants, I_diff: (i % 2) / 2 + 1 / 4 };
      }
    } }],
    ["memory_without_integration", "BLOCKED_BIDIRECTIONAL_ABLATION", { control: "zero_sensing" }],
    ["report_without_dynamics", "BLOCKED_BIDIRECTIONAL_ABLATION", { mutate(artifacts) {
      const { observations } = mapRows(artifacts);
      for (const block of artifacts.labels.blocks) {
        const erased = observations.get(block.arms.find(arm => arm.name === "erase").id);
        for (const arm of block.arms) replaceScore(observations.get(arm.id), erased.z_op);
      }
    } }],
    ["paired_permutation", "BLOCKED_CN3_FALSIFICATION_OR_UNCERTAINTY", { mutate(artifacts) {
      const rows = shamRows(artifacts);
      const data = rows.map(row => row.observed.z_op);
      for (const [i, row] of rows.entries()) replaceScore(row.observed, data[(i + 1) % rows.length]);
    } }],
    ["block_label_permutation", "BLOCKED_RANDOMIZED_BLOCK_RISK_OR_PERMUTATION", { mutate({ labels }) {
      const classes = labels.blocks.map(block => block.assigned_class);
      for (const [i, block] of labels.blocks.entries()) block.assigned_class = classes[(i + 1) % classes.length];
    } }],
    ["feedback_cut", "BLOCKED_BIDIRECTIONAL_ABLATION", { control: "zero_feedback" }],
    ["total_replica", "BLOCKED_TOTAL_REPLICA_OR_INSUFFICIENT_MARGIN", { mutate({ predictions }) {
      for (const row of predictions) for (const id of Object.keys(row.rival_predictions)) {
        row.rival_predictions[id] = row.fitted_prediction;
      }
    } }],
    ["preregistration_sha256", "BLOCKED_PREREGISTRATION_SHA256", {}, directory => {
      fs.appendFileSync(path.join(directory, "design.json"), "\n");
    }],
    ["early_unblind", "BLOCKED_BLINDING_QUARANTINE", { alterTimes(times) { times.unblind = times.acquisition; } }],
    ["refreeze_without_published_anchor", "BLOCKED_PREREGISTRATION_FREEZE_ANCHOR", {}, (_, trust) => {
      trust.freeze_record_sha256 = "0".repeat(64);
    }],
    ["wrong_evaluator", "BLOCKED_EVALUATOR_FINGERPRINT", { mutate({ design }) {
      design.evaluator_sha256 = "0".repeat(64);
    } }],
    ["compromised_block_independence", "BLOCKED_CAMPAIGN_BLOCK_INDEPENDENCE", { mutate({ labels }) {
      labels.blocks[1].donor_id = labels.blocks[0].donor_id;
      labels.blocks[1].donor_history_sha256 = labels.blocks[0].donor_history_sha256;
    } }],
    ["unmatched_physical_state", "BLOCKED_CN3_MATCHING", { mutate({ labels }) {
      labels.blocks[0].arms.find(arm => arm.name === "erase").physical_sha256 = "1".repeat(64);
    } }],
    ["reviewer_veto", "BLOCKED_HUMAN_VETO", { reviewDecision: "veto" }],
    ["reviewer_signature_tamper", "BLOCKED_HUMAN_VETO_SIGNATURE", {}, directory => {
      const filename = path.join(directory, "review.record.json");
      const record = JSON.parse(fs.readFileSync(filename, "utf8"));
      fs.writeFileSync(filename, JSON.stringify({ ...record, rationale: "tampered review receipt" }));
    }],
    ["nonzero_fiber_over_budget", "BLOCKED_ESTIMATOR_UNVERIFIED", { mutate({ design }) {
      design.bridge_model.epsilon.I_id = 1 / 8192;
    } }],
    ["operational_panel_incompatible_regime", "BLOCKED_OPERATIONAL_PANEL", { mutate({ operational_panel: panel }) {
      panel[0].continuity.return.incompatible = true;
    } }],
    ["pulse_outside_noise_support", "BLOCKED_BIDIRECTIONAL_ABLATION", { mutate(artifacts) {
      shamRows(artifacts)[0].observed.f[5] += 0.01;
    } }],
    ["mechanistic_forecast_not_replayed", "BLOCKED_FROZEN_RIVAL_PREDICTION_MISMATCH", { mutate({ predictions, calibration }) {
      const { forecastCommitment } = require("./lib/campaign-v2-design");
      predictions[0].rival_predictions.scalar_arx += 0.01;
      calibration.rivals.scalar_arx.forecast_sha256 = forecastCommitment(predictions, "scalar_arx");
    } }],
    ["external_without_attestation", "BLOCKED_EXTERNAL_HOLDOUT_ATTESTATION", { control: "external_without_attestation" }],
    ["leak_audit_missing", "BLOCKED_LEAK_AUDIT_INVALID_OR_MISSING", { mutate(artifacts) { artifacts.leak_audit = null; } }],
    ["leak_audit_invalid", "BLOCKED_LEAK_AUDIT_INVALID_OR_MISSING", { mutate({ leak_audit: audit }) { audit.rows[1].id = audit.rows[0].id; } }],
    ["leak_audit_inconsistent_cap", "BLOCKED_LEAK_AUDIT_CAP_INCONSISTENT", { mutate({ leak_audit: audit }) {
      for (const row of audit.rows) row.flagged = true;
    } }],
    ["family_alpha_overflow", "BLOCKED_CAMPAIGN_SCHEMA", { mutate({ design }) { design.alpha_allocation.pulse = 0.02; } }]
  ];
}

function selfTest(directory) {
  fs.mkdirSync(directory);
  const positiveDirectory = path.join(directory, "positive");
  fs.mkdirSync(positiveDirectory);
  const { trust } = prepareFixture(positiveDirectory);
  writeJson(positiveDirectory, "test-role-keys.json", trust);
  const positive = evaluateCampaign(positiveDirectory, trust);
  writeJson(directory, "positive-report.json", positive);
  const sealedDirectory = path.join(directory, "positive-blind");
  fs.mkdirSync(sealedDirectory);
  const blindFiles = ["freeze.record", "acquisition.record", ...FILES_V2.freeze, ...FILES_V2.acquisition];
  for (const file of blindFiles) fs.copyFileSync(path.join(positiveDirectory, file + ".json"), path.join(sealedDirectory, file + ".json"));
  const blind = blindCampaign(sealedDirectory, trust);
  assert.deepEqual(blind.blockers, [], "Unopened reserve must be independently scorable");
  assert.deepEqual(blind.scores, JSON.parse(fs.readFileSync(path.join(positiveDirectory, "blind_scores.json"), "utf8")));
  assert.deepEqual(blind.receipt, JSON.parse(fs.readFileSync(path.join(positiveDirectory, "blind_receipt.json"), "utf8")));
  const zeroDir = path.join(directory, "zero-leak-positive");
  fs.mkdirSync(zeroDir);
  const zero = prepareFixture(zeroDir, { control: "zero_leak" });
  writeJson(zeroDir, "test-role-keys.json", zero.trust);
  const zeroReport = evaluateCampaign(zeroDir, zero.trust);
  assert.equal(zeroReport.technical_pass, true, JSON.stringify(zeroReport.blocking_reasons));
  assert.equal(zeroReport.assignment_risk.inference.leakUpper, 0);
  const negatives = [];
  for (const [name, expected, fixtureOptions, rawMutation] of controls()) {
    const target = path.join(directory, name);
    fs.mkdirSync(target);
    const { trust: localTrust } = prepareFixture(target, fixtureOptions);
    if (rawMutation) rawMutation(target, localTrust);
    writeJson(target, "test-role-keys.json", localTrust);
    const report = evaluateCampaign(target, localTrust);
    negatives.push({ name, expected, blocked: report.blocking_reasons.includes(expected)
      && report.technical_pass !== true && report.external_support_certified === false,
    blocking_reasons: report.blocking_reasons, raw_v31_verdict: report.legacy_v31_diagnostic?.raw_v31_verdict,
    raw_v31_blockers: report.legacy_v31_diagnostic?.technical_blockers,
    external_holdout_used: report.external_holdout_used,
    legacy_external_holdout_used: report.legacy_v31_diagnostic?.threshold_calibration_lineage?.external_holdout_used,
    signed_best_rival_margin: report.rival?.by_rival[report.rival.strongest_rival]?.margin?.estimate,
    error: report.error });
  }
  const leakedBlindDirectory = blindCampaign(positiveDirectory, trust);
  negatives.push({ name: "labels_present_during_blind_scoring", expected: "BLOCKED_BLINDING_QUARANTINE",
    blocked: leakedBlindDirectory.blockers.includes("BLOCKED_BLINDING_QUARANTINE") && !leakedBlindDirectory.scores,
    blocking_reasons: leakedBlindDirectory.blockers });
  const summary = {
    evidence_label: DRY_RUN, external_support_certified: false,
    positive: { verdict: positive.verdict, blocking_reasons: positive.blocking_reasons,
      legacy_v31_blockers: positive.legacy_v31_diagnostic?.technical_blockers,
      error: positive.error },
    negative_rejections: negatives.filter(item => item.blocked).length, negative_trials: negatives.length,
    negative_controls: negatives
  };
  writeJson(directory, "suite-summary.json", summary);
  console.log(JSON.stringify(summary, null, 2));
  assert.equal(positive.technical_pass, true, "Positive dry-run did not clear scoped technical gates");
  assert.deepEqual(positive.legacy_v31_diagnostic.technical_blockers, []);
  assert.equal(positive.external_support_certified, false);
  assert(Object.values(positive.finite_bridge_certificate.h2.constants).every(value => value.omega_i > 0 && value.K_i > 0));
  assert(positive.assignment_risk.inference.leakUpper > 0);
  assert.equal(positive.operational_measurements.independentBlocks, 2048);
  assert(negatives.every(control => control.blocked), "A negative control missed its designated blocker");
  for (const name of ["affine_leakage", "miller_madow_leakage", "serial_between_blocks", "straw_man", "low_variance_rival", "missing_witness_type", "unmodeled_ar1", "type_confusion", "circular_fitting"]) {
    const control = negatives.find(item => item.name === name);
    assert(control.raw_v31_blockers?.includes(control.expected), `Legacy gate did not reject ${name}`);
    assert.equal(control.raw_v31_verdict, "BLOCKED_FOUNDATION_FIRST_GATES");
  }
  const candidate = negatives.find(item => item.name === "external_without_attestation");
  assert.equal(candidate.external_holdout_used, false);
  assert.equal(candidate.legacy_external_holdout_used, false);
  assert(negatives.find(control => control.name === "total_replica").signed_best_rival_margin <= 0);
}

function saveJson(filename, data) {
  const output = path.resolve(filename);
  writeJson(path.dirname(output), path.basename(output), data);
}

const jsonFile = filename => JSON.parse(fs.readFileSync(filename, "utf8"));

function main(args) {
  if (args.length === 3 && args[0] === "--self-test" && args[1] === "--output") {
    selfTest(path.resolve(args[2]));
  } else if (args.length === 1 && args[0] === "--fingerprint") {
    console.log(evaluatorFingerprint());
  } else if ([6, 8].includes(args.length) && args[0] === "--sign-phase" && args[2] === "--phase" && args[4] === "--key"
      && (args.length === 6 || args[6] === "--context")) {
    const context = args.length === 8 ? jsonFile(args[7]) : undefined;
    const anchor = writePhaseRecord(path.resolve(args[1]), args[3], fs.readFileSync(args[5]), context, context);
    console.log(JSON.stringify({ phase: args[3], sha256: anchor }));
  } else if (args.length === 6 && args[0] === "--score-blind" && args[2] === "--trust" && args[4] === "--out") {
    const blind = blindCampaign(path.resolve(args[1]), jsonFile(args[3]));
    if (blind.blockers.length) {
      console.log(JSON.stringify({ verdict: "PROTOCOL_VIOLATION_QUARANTINE", blocking_reasons: blind.blockers,
        external_support_certified: false, error: blind.error }));
      process.exitCode = 1;
    } else {
      saveJson(args[5], blind.scores);
      if (blind.receipt) saveJson(path.join(path.dirname(args[5]), "blind_receipt.json"), blind.receipt);
      console.log(JSON.stringify({ verdict: "BLIND_SCORES_WRITTEN", rows: blind.scores.length, external_support_certified: false }));
    }
  } else if (args.length === 6 && args[0] === "--evaluate" && args[2] === "--trust" && args[4] === "--out") {
    const report = evaluateCampaign(path.resolve(args[1]), jsonFile(args[3]));
    saveJson(args[5], report);
    console.log(JSON.stringify({ evidence_label: report.evidence_label,
      external_support_certified: report.external_support_certified,
      verdict: report.verdict, blocking_reasons: report.blocking_reasons }));
    if (report.blocking_reasons.length) process.exitCode = 1;
  } else {
    throw new Error("Use --fingerprint, --self-test, --sign-phase, --score-blind, or --evaluate as documented in the campaign protocol");
  }
}

if (require.main === module) main(process.argv.slice(2));
module.exports = { controls, selfTest };
