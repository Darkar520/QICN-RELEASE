"use strict";

const crypto = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");
const { spawnSync } = require("node:child_process");
const { parseArgs } = require("node:util");
const { digestRecord } = require("../lib/campaign-provenance");
const { analyze, command, Blocked, fileDigest, freshOutput, loadJson, requireGate, saveJson, sha256 } =
  require("./common.cjs");
const { syntheticModel } = require("./simulator.cjs");
const { action, conduct, fileMap, scientificNegative } = require("./opcion1_campaign.cjs");

const FLAGS = { evidence_label: "synthetic_dry_run", external_support_certified: false, external_holdout_used: false };
const REGIMES = ["S", "C1", "C2"];
const TRAIN_FILES = ["opcion1_models.py", "opcion1_design.py", "opcion1_fit.py"];
const PROGRAM_FILES = [...TRAIN_FILES, "opcion1_protocol.py", "opcion1_campaign.cjs", "verify_opcion1.cjs",
  "custody.cjs", "memory_rivals.py", "trained_closed_loop_rivals.py", "analysis.py", "../v2/empirical_bernstein.py"];
const CONTROLS = {
  nc_o1_budget_exceeded: "BLOCKED_MEMORY_RIVAL_BUDGET",
  nc_o1_horizon_or_speed_rescaling_leak: "BLOCKED_HOLDOUT_LEAK_OR_HORIZON_RESCALING",
  nc_o1_weak_rival_fails_linear_no_memory: "BLOCKED_WEAK_MEMORY_RIVAL",
  nc_o1_alpha_family_overflow: "BLOCKED_ALPHA_FAMILY_OVERFLOW",
  nc_o1_regime_c1_leaky_truth_blocks_qicn: "NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL",
  nc_o1_regime_c2_gru_truth_blocks_qicn: "NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL"
};

const programs = () => Object.fromEntries(PROGRAM_FILES.map(name => [name, sha256(fs.readFileSync(path.join(__dirname, name)))]));

function savedControls(commandName, root) {
  const stage = path.join(root, "primary", "S", "bundle");
  const data = loadJson(stage, "calibration_4b_plan");
  if (commandName === "nc_o1_alpha_family_overflow") {
    const allocation = data.plan.family_allocation;
    allocation["S:D"] = "100000000000000000000000000001/48000000000000000000000000000000";
    action("alpha", { allocation });
  } else if (commandName.startsWith("nc_o1_regime_")) {
    const regime = commandName === "nc_o1_regime_c1_leaky_truth_blocks_qicn" ? "C1" : "C2";
    const negative = scientificNegative(path.join(root, "primary", regime), programs(), regime);
    throw new Blocked(negative.verdict, negative);
  } else {
    const fitted = loadJson(stage, "memory_rival_fit");
    const rival = fitted.models.R_gru_closed;
    if (commandName === "nc_o1_budget_exceeded") rival.weights.push(1);
    if (commandName === "nc_o1_horizon_or_speed_rescaling_leak") rival.readout_by_horizon = { T256: [1.1] };
    if (commandName === "nc_o1_weak_rival_fails_linear_no_memory") {
      const diag = rival.selection.validation;
      diag.baseline_rms.LINEAR_NO_MEMORY = diag.rms;
    }
    action("guard", { fitted });
  }
  return { verdict: "UNEXPECTED_CONTROL_ACCEPTANCE", ...FLAGS };
}

function importFit(dir, regime, current, model) {
  const supplied = loadJson(dir, "training-provenance");
  requireGate(supplied.model_sha256 === digestRecord(model)
    && TRAIN_FILES.every(name => supplied.program_sha256[name] === current[name]), "BLOCKED_PROTOCOL_FIT_PROVENANCE");
  const terminal = loadJson(dir, "training-exit-" + regime);
  requireGate(terminal.exit_code === 0, terminal.verdict, terminal.detail);
  return loadJson(dir, "prepared-" + regime);
}

function run(output, prepared) {
  const root = freshOutput(output);
  const seedValue = process.env.QICN_OPCION1_CUSTODY_SEED;
  requireGate(seedValue === undefined || /^[0-9a-f]{64}$/.test(seedValue), "BLOCKED_CUSTODIAN_KEYS");
  const seed = seedValue ? Buffer.from(seedValue, "hex") : crypto.randomBytes(32);
  const current = programs();
  const model = syntheticModel(FLAGS.evidence_label);
  const certificate = { ...analyze("certify", model), ...FLAGS };
  const proto = {};
  const setup = path.join(root, "pre-reserve");
  fs.mkdirSync(setup);
  for (const regime of REGIMES) {
    const fit = prepared ? importFit(prepared, regime, current, model) : action("train", { regime, model });
    requireGate(Object.keys(fit.adjoint).length === 4 && Object.values(fit.adjoint).every(x => x < 2e-9),
      "BLOCKED_PROTOCOL_ADJOINT");
    const plan = action("plan", { regime, model, fit });
    proto[regime] = { regime, model, fit, plan, certificate, programs: current };
    saveJson(setup, regime, { fit, plan, ...FLAGS });
  }
  saveJson(setup, "freeze-before-reserve", { ...FLAGS, model_sha256: digestRecord(model),
    programs: current, records: Object.fromEntries(REGIMES.map(regime => [regime, fileDigest(setup, regime)])) });
  const campaign = pass => {
    const target = path.join(root, pass);
    fs.mkdirSync(target);
    return Object.fromEntries(REGIMES.map(regime => [regime, conduct(path.join(target, regime), seed, proto[regime])]));
  };
  const primary = campaign("primary");
  const replay = campaign("replay");
  const bytes = fileMap(path.join(root, "primary"));
  requireGate(digestRecord(primary) === digestRecord(replay)
    && digestRecord(bytes) === digestRecord(fileMap(path.join(root, "replay"))), "BLOCKED_PROTOCOL_REPRODUCIBILITY");
  const controls = Object.entries(CONTROLS).map(([name, expected]) => {
    const child = spawnSync(process.execPath, [__filename, "--control", name, "--root", root],
      { encoding: "utf8", maxBuffer: 32 * 1024 * 1024 });
    requireGate(!child.error && child.stdout, "BLOCKED_PROTOCOL_CONTROL_FAILED", { name, status: child.status });
    const record = JSON.parse(child.stdout);
    const log = Buffer.from(child.stdout + (child.stderr ?? ""));
    fs.writeFileSync(path.join(root, name + ".log"), log, { flag: "wx" });
    requireGate(child.status === 2 && record.verdict === expected, "BLOCKED_PROTOCOL_CONTROL_FAILED",
      { name, expected, actual: record.verdict, exit_code: child.status });
    return { name, verdict: record.verdict, exit_code: child.status, sha256: sha256(log) };
  });
  const result = { verdict: "PASS", ...FLAGS, scenarios: primary, controls,
    negative_rejections: controls.length, replay_files: Object.keys(bytes).length, replay_manifest_sha256: digestRecord(bytes),
    custody_seed_sha256: sha256(seed), adjoints: Object.fromEntries(REGIMES.map(r => [r, proto[r].fit.adjoint])) };
  saveJson(root, "reproducibility", { ...FLAGS, file_sha256: bytes });
  saveJson(root, "suite-summary", result);
  return result;
}

if (require.main === module) {
  command(() => {
    const { values } = parseArgs({ options: {
      output: { type: "string" }, "prepared-fits": { type: "string" }, control: { type: "string" }, root: { type: "string" }
    } });
    if (values.control) {
      requireGate(values.root && Object.hasOwn(CONTROLS, values.control), "BLOCKED_PROTOCOL_CONTROL_FAILED");
      return savedControls(values.control, values.root);
    }
    return run(values.output, values["prepared-fits"]);
  });
}
