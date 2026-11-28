"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { spawnSync } = require("node:child_process");
const { EXTERNAL_CANDIDATE, digestRecord, evaluatorFingerprint, verifyProvenance } =
  require("../lib/campaign-provenance");
const { selfTest, validateDirectory } = require("../validate-campaign-schema");
const { analyze, command, fileDigest, freshOutput, loadJson, requireGate, saveJson, sha256 } = require("./common.cjs");
const { auditTelemetry } = require("./ingest.cjs");
const { evaluate, checkIntervals } = require("./pipeline.cjs");
const { validate } = require("./schema.cjs");
const { syntheticModel, specification, readTemplate, makeCampaign } = require("./simulator.cjs");

const EVALUATOR_LF_BASELINE = "a0d145ff98970adac3ad5c529a2b6a9db8ff022e264b5f837b84c8da2f824efb";
const INNER = "rigid-identity-framework/scripts/";
const names = {
  nc_01_point_pass_uncertainty_fail: "BLOCKED_ROBUST_SMALL_GAIN_MARGIN_VIOLATED",
  nc_02_reset_residual_memory: "BLOCKED_RESET_RESIDUAL_MEMORY",
  nc_03_relay_load_or_sensor_artifact: "BLOCKED_RELAY_OR_SENSOR_ARTIFACT",
  nc_04_off_target_switch_deterioration: "BLOCKED_OFF_TARGET_SWITCH_DETERIORATION",
  nc_05_out_of_frozen_support: "BLOCKED_OUT_OF_FROZEN_SUPPORT",
  nc_06_sample_size_or_order_mismatch: "BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER",
  nc_07_ar1_serial_dependence: "BLOCKED_SERIAL_DEPENDENCE",
  nc_08_circular_pilot_leakage: "BLOCKED_CIRCULAR_PILOT_LEAKAGE",
  nc_09_alpha_family_overflow: "BLOCKED_ALPHA_FAMILY_OVERFLOW",
  nc_10_eb_extension_tamper_post_freeze: "BLOCKED_EXTENSION_FREEZE_SHA256",
  nc_11_external_unattested: "BLOCKED_EXTERNAL_HOLDOUT_ATTESTATION",
  nc_12_missing_frozen_coefficients: "BLOCKED_MISSING_FROZEN_COEFFICIENTS",
  nc_13_phase_mismatch: "BLOCKED_PHASE_ALIGNMENT",
  nc_14_wrong_units: "BLOCKED_PHYSICAL_TELEMETRY_UNITS",
  nc_15_extension_schema: "BLOCKED_EXTENSION_SCHEMA",
  nc_16_duplicate_custodian_keys: "BLOCKED_CAMPAIGN_SCHEMA",
  nc_17_tampered_chronology: "BLOCKED_BLINDING_QUARANTINE",
  nc_18_acquisition_tamper: "BLOCKED_EXTENSION_ACQUISITION_SHA256",
  nc_19_raw_acquisition_tamper: "BLOCKED_RAW_ACQUISITION_SHA256"
};

function changedArtifact(root, source, tag, target, change) {
  const directory = path.join(root, tag);
  fs.mkdirSync(directory);
  for (const name of fs.readdirSync(source)) {
    const file = path.join(directory, name);
    const original = path.join(source, name);
    if (name === target + ".json") fs.writeFileSync(file, change(fs.readFileSync(original)));
    else fs.copyFileSync(original, file);
  }
  return directory;
}

function oneByte(bytes) {
  assert.equal(bytes[bytes.length - 1], 10);
  bytes[bytes.length - 1] = 32;
  return bytes;
}

function control(id, root) {
  const directory = path.join(root, "internal");
  const trust = loadJson(root, "internal-trust");
  const plan = loadJson(directory, "calibration_4b_plan");
  const config = loadJson(directory, "eb_extension_config");
  const model = syntheticModel();
  const spec = specification();
  const analyzeContrasts = mutate => {
    const payload = loadJson(root, "eb_contrasts_input");
    mutate(payload);
    return analyze("infer", { ...payload, plan });
  };
  const audit = mutate => {
    const [block] = loadJson(directory, "bench_physical_telemetry").blocks;
    mutate(block.arms[0].telemetry);
    auditTelemetry([block], config, model);
  };
  switch (id) {
    case "nc_01_point_pass_uncertainty_fail": {
      assert.equal(analyze("certify", { ...model, boxes: Object.fromEntries(Object.entries(model.boxes)
        .map(([name, box]) => [name, { ...box, delta: [[0, 0], [0, 0]] }])) }).certificate.approved, true);
      model.boxes.stop_weights.delta = [[4, 0], [0, 4]];
      // With nonnegative nominals, this envelope is itself an admissible box point.
      return analyze("certify", model);
    }
    case "nc_02_reset_residual_memory":
      return audit(telemetry => { telemetry.reset_replicates[0].final[0] = 0.03; });
    case "nc_03_relay_load_or_sensor_artifact":
      return audit(telemetry => { telemetry.relay_load.value += 0.008; });
    case "nc_04_off_target_switch_deterioration": {
      const intervals = analyzeContrasts(input => {
        const row = input.contrasts.find(contrast => contrast.id === "off_target_equivalence");
        row.deltas = row.deltas.map((value, i) => value + input.contrasts[0].deltas[i]);
      });
      assert.equal(intervals.erasure_drop.passed, true);
      return checkIntervals(intervals);
    }
    case "nc_05_out_of_frozen_support":
      return analyzeContrasts(input => { input.contrasts[0].deltas[10] = 0.1000000001; });
    case "nc_06_sample_size_or_order_mismatch":
      return analyzeContrasts(input => { [input.block_ids[0], input.block_ids[1]] = [input.block_ids[1], input.block_ids[0]]; });
    case "nc_07_ar1_serial_dependence":
      return analyzeContrasts(input => {
        let prior = 0;
        let random = 752763;
        input.contrasts[0].deltas = input.contrasts[0].deltas.map(() => {
          random = (Math.imul(1664525, random) + 1013904223) >>> 0;
          prior = 0.97 * prior + 0.0005 * (2 * random / 2 ** 32 - 1);
          return 0.08 + prior;
        });
      });
    case "nc_08_circular_pilot_leakage":
      spec.reserve_manifest[0].preparation_sha256 = spec.effect_pilot[0].preparation_sha256;
      return analyze("calibrate", spec);
    case "nc_09_alpha_family_overflow":
      spec.allocations.erasure_drop = "0.005000000000000000000000001";
      return analyze("calibrate", spec);
    case "nc_10_eb_extension_tamper_post_freeze":
      return evaluate(changedArtifact(root, directory, id, "calibration_4b_plan", oneByte), trust);
    case "nc_11_external_unattested":
      return evaluate(path.join(root, "unattested-candidate"), loadJson(root, "unattested-candidate-trust"));
    case "nc_12_missing_frozen_coefficients":
      return analyze("certify", { boxes: { A: model.boxes.A } });
    case "nc_13_phase_mismatch":
      return audit(telemetry => { telemetry.phase.value = 0.2; });
    case "nc_14_wrong_units":
      return audit(telemetry => { telemetry.noise.unit = "mV"; });
    case "nc_15_extension_schema": {
      const input = loadJson(root, "eb_contrasts_input");
      input.external_support_certified = true;
      return validate("eb_contrasts_input", input);
    }
    case "nc_16_duplicate_custodian_keys":
      trust.role_public_keys.score = trust.role_public_keys.freeze;
      return evaluate(directory, trust);
    case "nc_17_tampered_chronology": {
      const changed = changedArtifact(root, directory, id, "acquisition.record", bytes => {
        const record = JSON.parse(bytes);
        record.issued_at = loadJson(directory, "freeze.record").issued_at;
        return JSON.stringify(record) + "\n";
      });
      const verified = verifyProvenance(changed, trust);
      const reason = names[id];
      requireGate(!verified.blockers.includes(reason), reason, verified.blockers);
      return verified;
    }
    case "nc_18_acquisition_tamper":
      return evaluate(changedArtifact(root, directory, id, "bench_physical_telemetry", oneByte), trust);
    case "nc_19_raw_acquisition_tamper": {
      const raw = oneByte(fs.readFileSync(path.join(root, "internal-raw.json")));
      return evaluate(directory, trust, raw);
    }
    default:
      throw new Error("Unknown control");
  }
}

function run(output) {
  const repo = path.resolve(__dirname, "../../..");
  const baseline = loadJson(path.join(__dirname,
    "../../docs/ai-platform-outputs/external-campaigns/PASO_4B_CALIBRATION_AND_KIT_2026-11-27"), "SHA256_PRE_4B");
  const sources = Object.keys(baseline.groups.evaluator_files);
  const normalized = Object.fromEntries(sources.map(file => [
    file.slice(INNER.length), sha256(fs.readFileSync(path.join(repo, file), "utf8").replace(/\r\n/g, "\n"))
  ]));
  requireGate(digestRecord(normalized) === EVALUATOR_LF_BASELINE, "BLOCKED_EVALUATOR_FINGERPRINT");
  const root = freshOutput(output);
  const template = readTemplate(root);
  const positive = makeCampaign(root, template);
  const { receipt, inputs } = evaluate(positive.directory, positive.trust, positive.rawBytes);
  assert.equal(receipt.verdict, "INTERNAL_DRY_RUN_ONLY");
  assert.equal(receipt.legacy.verdict, "TECHNICAL_GATES_CLEAR_INTERNAL_DRY_RUN");
  assert.equal(receipt.legacy_evaluator_sha256, evaluatorFingerprint());
  assert.equal(receipt.external_support_certified, false);
  assert.equal(receipt.external_holdout_used, false);
  saveJson(root, "eb_contrasts_input", inputs);
  saveJson(root, "eb_extension_receipt", receipt);
  const historicalSchema = validateDirectory(positive.directory, positive.trustPath);
  makeCampaign(root, template, EXTERNAL_CANDIDATE);
  const controls = Object.entries(names).map(([id, reason]) => {
    const child = spawnSync(process.execPath, [__filename, "--control", id, root],
      { encoding: "utf8", maxBuffer: 16 * 1024 * 1024 });
    const log = id + ".log";
    const bytes = Buffer.from((child.stdout ?? "") + (child.stderr ?? ""));
    fs.writeFileSync(path.join(root, log), bytes);
    const raw = JSON.parse(child.stdout);
    assert.equal(child.status, 2, id);
    assert.equal(raw.verdict, reason, id);
    assert.equal(raw.external_support_certified, false, id);
    assert.equal(raw.external_holdout_used, false, id);
    if (id === "nc_11_external_unattested") {
      assert(raw.detail.legacy.blocking_reasons.includes("BLOCKED_EXTERNAL_HOLDOUT_ATTESTATION"));
      assert(Object.values(raw.detail.intervals).every(row => row.passed));
    }
    return { id, exit_code: child.status, verdict: raw.verdict, sha256: sha256(bytes) };
  });
  const plan = positive.plan;
  const summary = {
    verdict: receipt.verdict, legacy_verdict: receipt.legacy.verdict, n_frozen: receipt.n_frozen,
    legacy_pulse_minimum: plan.legacy_pulse_minimum, power_at_frozen_n: plan.power_at_frozen_n,
    sensitivity: plan.power_matrix.map(({ rows, ...design }) => design),
    epsilon_inst: plan.epsilon_inst, robust_certificate: positive.cert.certificate,
    historical_schema: historicalSchema, historical_shape_rejections: selfTest(),
    external_holdout_used: false, external_support_certified: false,
    mandatory_rejections: "11/11", all_rejections: controls.length + "/" + controls.length, controls,
    files: Object.fromEntries(["eb_contrasts_input", "eb_extension_receipt"]
      .map(name => [name + ".json", fileDigest(root, name)]))
  };
  saveJson(root, "suite-summary", summary);
  return summary;
}

if (require.main === module) {
  command(() => {
    const [flag, first, second] = process.argv.slice(2);
    if (flag === "--control") {
      control(first, second);
      return { verdict: "UNEXPECTED_ACCEPTANCE", external_support_certified: false };
    }
    requireGate(flag === "--output", "BLOCKED_ISOLATED_OUTPUT_REQUIRED");
    return run(first);
  });
}
