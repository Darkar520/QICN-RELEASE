"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { spawnSync } = require("node:child_process");
const { EXTERNAL_CANDIDATE } = require("../lib/campaign-provenance");
const { selfTest, validateDirectory } = require("../validate-campaign-schema");
const { analyze, command, Blocked, fileDigest, freshOutput, loadJson, saveJson, requireGate, sha256 } =
  require("./common.cjs");
const { evaluate } = require("./pipeline.cjs");
const { JOINT, STANDALONE } = require("./custody.cjs");
const { FLAGS } = require("./blind_bench.cjs");
const { DISTINCTIVE, INCONCLUSIVE } = require("./bench_v2.cjs");
const { syntheticModel } = require("./simulator.cjs");
const { STRUCTURAL, CONTROL, TIMES, buildPlanning, makeCampaignV2 } = require("./simulator_v2.cjs");
const { prepareLegacyHarness } = require("./legacy_joint.cjs");

const CONTROL_REASONS = {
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
  nc_16_duplicate_custodian_keys: "BLOCKED_CUSTODIAN_KEYS",
  nc_17_tampered_chronology: "BLOCKED_BLINDING_QUARANTINE",
  nc_18_acquisition_tamper: "BLOCKED_EXTENSION_ACQUISITION_SHA256",
  nc_19_raw_acquisition_tamper: "BLOCKED_RAW_ACQUISITION_SHA256",
  nc_20_reset_increment_unphysical: "BLOCKED_RESET_INCREMENT_UNPHYSICAL",
  nc_21_intrablock_order_or_arm_time_violation: "BLOCKED_INTRA_BLOCK_ORDER_OR_ARM_TIME",
  nc_22_acquisition_label_leak: "BLOCKED_ACQUISITION_LABEL_LEAK",
  nc_23_weak_memory_rival_rejected: "BLOCKED_WEAK_MEMORY_RIVAL",
  nc_24_memory_rival_budget_exceeded: "BLOCKED_MEMORY_RIVAL_BUDGET",
  nc_25_regime_b_blocks_distinctive_claim: INCONCLUSIVE,
  nc_26_legacy_alpha_rounded_overflow: "BLOCKED_JOINT_FAMILY_CONTRACT",
  nc_27_reset_increment_uncertainty: "BLOCKED_RESET_UNCERTAINTY"
};

const code = name => Number(name.slice(3, 5));
const suiteCase = (root, name) => path.join(root, name);
const syntheticBundle = (root, label) => {
  const location = suiteCase(root, label);
  return { location, directory: path.join(location, "bundle"),
    trust: loadJson(location, "trust") };
};

function changeOneByte(bytes) {
  assert.equal(bytes.at(-1), 10);
  bytes[bytes.length - 1] = 32;
  return bytes;
}

function cloneTampered(root, source, name, target) {
  const directory = path.join(root, name);
  fs.mkdirSync(directory);
  for (const entry of fs.readdirSync(source)) {
    const input = path.join(source, entry);
    const output = path.join(directory, entry);
    if (entry === target + ".json") fs.writeFileSync(output, changeOneByte(fs.readFileSync(input)));
    else fs.copyFileSync(input, output);
  }
  return directory;
}

function armByName(raw, labels, name, i) {
  const id = labels.blocks[i].arms.find(row => row.name === name).id;
  return raw.blocks[i].arms.find(arm => arm.id === id);
}

const signedCases = {
  2: { mutatePhysical: (raw, labels) => { armByName(raw, labels, "sham", 0).telemetry.reset_replicates[0].final[0] = 0.03; } },
  3: { mutatePhysical: (raw, labels) => { armByName(raw, labels, "sham", 0).telemetry.relay_load.value += 0.008; } },
  4: { mutatePhysical: (raw, labels) => {
    for (const [i] of raw.blocks.entries()) {
      const arm = armByName(raw, labels, "off_target_switch", i);
      for (const j of [20, 21, 22]) {
        const row = arm.signal[j];
        row.value += row.value > 0.5 ? -0.23 : 0.23;
      }
    }
  } },
  13: { mutatePhysical: (raw, labels) => { armByName(raw, labels, "sham", 0).telemetry.phase.value = 0.2; } },
  14: { mutatePhysical: (raw, labels) => { armByName(raw, labels, "sham", 0).telemetry.noise.unit = "mV"; } },
  17: { times: { ...TIMES, review: TIMES.unblind } },
  21: { forceInvalidScoreChain: true, mutateAcquisition: acquired => {
    const arms = acquired.bench_physical_telemetry.blocks[0].arms;
    arms[1].started_at = arms[0].started_at;
  } },
  22: { forceInvalidScoreChain: true, mutateAcquisition: acquired => {
    acquired.bench_physical_telemetry.blocks[0].arms[0].name = "off_target_switch";
  } },
  23: { mutateFreeze: data => { data.memory_rival_fit.fits.m2.validation.variance_ratio = 0.01; } },
  24: { mutateFreeze: data => {
    const fit = data.memory_rival_fit.fits.m1;
    fit.coefficients.push(0.1);
    fit.budget.param_count += 1;
  } }
};

function runControl(root, name) {
  const index = code(name);
  const { directory, trust, location } = syntheticBundle(root, "standalone-A");
  const plan = loadJson(directory, "calibration_4b_plan");
  const model = syntheticModel();
  const infer = mutate => {
    const inputs = loadJson(location, "eb_contrasts_input");
    mutate(inputs);
    return analyze("infer", { ...inputs, plan });
  };
  if (Object.hasOwn(signedCases, index)) {
    const item = syntheticBundle(root, name);
    return evaluate(item.directory, item.trust);
  }
  switch (index) {
    case 1: {
      const nominal = structuredClone(model);
      for (const box of Object.values(nominal.boxes)) box.delta = [[0, 0], [0, 0]];
      assert.equal(analyze("certify", nominal).certificate.approved, true);
      model.boxes.stop_weights.delta = [[8, 0], [0, 8]];
      return analyze("certify", model);
    }
    case 5: return infer(input => { input.contrasts[0].deltas[10] = 0.1000000001; });
    case 6: return infer(input => { [input.block_ids[0], input.block_ids[1]] = [input.block_ids[1], input.block_ids[0]]; });
    case 7: return infer(input => {
      let prior = 0;
      let random = 752763;
      input.contrasts[0].deltas = input.contrasts[0].deltas.map(() => {
        random = (Math.imul(1664525, random) + 1013904223) >>> 0;
        prior = 0.97 * prior + 0.0005 * (2 * random / 2 ** 32 - 1);
        return 0.08 + prior;
      });
    });
    case 8:
      plan.specification.reserve_manifest[0].preparation_sha256 = plan.specification.effect_pilot[0].preparation_sha256;
      return analyze("calibrate", plan.specification);
    case 9:
      plan.specification.allocations.erasure_drop = "0.008333333333333333333333334";
      return analyze("calibrate", plan.specification);
    case 10: return evaluate(cloneTampered(root, directory, name, "calibration_4b_plan"), trust);
    case 11: {
      const item = syntheticBundle(root, name);
      return evaluate(item.directory, item.trust);
    }
    case 12: return analyze("certify", { boxes: { A: model.boxes.A } });
    case 15: {
      const input = loadJson(location, "eb_contrasts_input");
      input.external_support_certified = "false";
      return require("./schema.cjs").validate("eb_contrasts_input", input, 2);
    }
    case 16:
      trust.role_public_keys.score = trust.role_public_keys.freeze;
      return evaluate(directory, trust);
    case 18: return evaluate(cloneTampered(root, directory, name, "bench_physical_telemetry"), trust);
    case 19: return evaluate(directory, trust, changeOneByte(fs.readFileSync(path.join(location, "bench-raw.json"))));
    case 20:
      model.reset.increments[0][0] = 0.5;
      return analyze("certify", model);
    case 25: {
      const item = syntheticBundle(root, "standalone-B");
      const result = evaluate(item.directory, item.trust);
      requireGate(result.receipt.verdict !== INCONCLUSIVE, INCONCLUSIVE, result.receipt.intervals);
      return result;
    }
    case 26: return analyze("legacy_budget", {
      design_json: '{"alpha":0.025000000000000000000001,"alpha_allocation":{"pulse":0.005,"permutation":0.003},"pulse":{"negative_equivalence_margin":0.1},"assignment_risk":{"permutation_alpha":0.003},"cn3":{"independent_blocks":2048}}',
      legacy: { alpha: "0.025", pulse_alpha: "0.005", pulse_equivalence: "0.10" }, n_frozen: 2048
    });
    case 27:
      model.reset.delta_increment[1][0] = 0.002;
      return analyze("certify", model);
    default: throw new Error("Unknown negative control");
  }
}

function startCase(root, name, options) {
  const directory = suiteCase(root, name);
  fs.mkdirSync(directory);
  return makeCampaignV2(directory, options);
}

function labeledRun(root, name, options, expected) {
  const item = startCase(root, name, options);
  const { receipt, inputs } = evaluate(item.directory, item.trust, item.rawBytes);
  assert.equal(receipt.verdict, expected);
  assert.equal(receipt.external_support_certified, false);
  assert.equal(receipt.external_holdout_used, false);
  const location = suiteCase(root, name);
  saveJson(location, "eb_extension_receipt", receipt);
  saveJson(location, "eb_contrasts_input", inputs);
  const { n_frozen, mode, verdict, memory_diagnostic, intervals, legacy } = receipt;
  return { mode, n_frozen, verdict, memory_diagnostic, intervals, legacy_verdict: legacy?.verdict ?? null,
    sha256: fileDigest(location, "eb_extension_receipt"), contrast_input_sha256: fileDigest(location, "eb_contrasts_input") };
}

function verifyFrozenEvaluator() {
  const manifest = loadJson(path.join(__dirname,
    "../../docs/ai-platform-outputs/external-campaigns/PASO_4B_1B_STRONG_MEMORY_RIVAL_2026-11-27"), "SHA256_PRE");
  const repo = path.resolve(__dirname, "../../..");
  const { digestRecord } = require("../lib/campaign-provenance");
  const records = Object.keys(manifest.groups.evaluator_files).map(file =>
    [file.slice("rigid-identity-framework/scripts/".length),
      sha256(fs.readFileSync(path.join(repo, file), "utf8").replace(/\r\n/g, "\n"))]);
  requireGate(records.length === 13 && digestRecord(Object.fromEntries(records)) === manifest.evaluator_lf_sha256,
    "BLOCKED_EVALUATOR_FINGERPRINT");
}

function run(output, full) {
  verifyFrozenEvaluator();
  const root = freshOutput(output);
  const planning = buildPlanning(STANDALONE, STRUCTURAL);
  const modes = { "standalone-A": labeledRun(root, "standalone-A", { planning }, DISTINCTIVE) };
  if (full) modes["standalone-B"] = labeledRun(root, "standalone-B", { regime: CONTROL }, INCONCLUSIVE);
  const fixtureRoot = path.join(root, "joint-fixture");
  fs.mkdirSync(fixtureRoot);
  const legacy = prepareLegacyHarness(fixtureRoot);
  modes["joint-A"] = labeledRun(root, "joint-A", { mode: JOINT, legacyHarness: legacy }, DISTINCTIVE);
  const joint = syntheticBundle(root, "joint-A");
  const legacyTrust = { schema: "qicn.external-campaign-trust.v1", freeze_record_sha256: joint.trust.legacy_freeze_sha256,
    role_public_keys: joint.trust.role_public_keys };
  saveJson(joint.location, "legacy-trust", legacyTrust);
  const historicSchema = validateDirectory(path.join(joint.directory, "legacy"), path.join(joint.location, "legacy-trust.json"));
  const tests = Object.entries(CONTROL_REASONS).filter(([name]) => full || code(name) <= 22 || code(name) >= 26);
  const controls = [];
  for (const [name, reason] of tests) {
    const index = code(name);
    if (Object.hasOwn(signedCases, index)) startCase(root, name, { planning, ...signedCases[index] });
    if (index === 11) startCase(root, name, { origin: EXTERNAL_CANDIDATE });
    const child = spawnSync(process.execPath, [__filename, "--control", name, root],
      { encoding: "utf8", maxBuffer: 16 * 1024 * 1024 });
    const output = Buffer.from((child.stdout ?? "") + (child.stderr ?? ""));
    fs.writeFileSync(path.join(root, name + ".log"), output);
    const raw = JSON.parse(child.stdout);
    assert.equal(child.status, 2, name + ": " + raw.verdict);
    assert.equal(raw.verdict, reason, name);
    assert.equal(raw.external_support_certified, false, name);
    assert.equal(raw.external_holdout_used, false, name);
    controls.push({ id: name, verdict: raw.verdict, exit_code: child.status, sha256: sha256(output) });
  }
  const result = { verdict: "PASS", ...FLAGS, modes, historicSchema, historical_shape_rejections: selfTest(),
    negative_rejections: controls.length, negative_total: tests.length, controls };
  saveJson(root, "suite-summary", result);
  return result;
}

if (require.main === module) {
  command(() => {
    const [flag, value, root] = process.argv.slice(2);
    if (flag === "--control") {
      runControl(root, value);
      return { verdict: "UNEXPECTED_ACCEPTANCE", ...FLAGS };
    }
    requireGate(flag === "--output" && (!root || root === "--memory-rivals"), "BLOCKED_ISOLATED_OUTPUT_REQUIRED");
    return run(value, root === "--memory-rivals");
  });
}

module.exports = { run };
