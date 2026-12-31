"use strict";

const POLICY_BOUNDARY = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false";

const fs = require("node:fs");
const path = require("node:path");
const assert = require("node:assert/strict");
const { BOUNDARY } = require("./lib/phase1b-runtime.cjs");

const JOBS = ["node-canon", "lean-formal", "python-controls"];
const POLICY_REASONS = ["BLOCKED_FOUNDATION_FIRST_GATES", "BLOCKED_NO_REGISTERED_HUMAN_REVIEWER"];
const AXIOMS = ["Classical.choice", "Quot.sound", "propext"];
const PUBLIC_DECLARATIONS = { QICNLean: 3096, QICNLeanV2: 515 };
const KERNEL_SYMBOLS = { QICNLean: 4466, QICNLeanV2: 648 };
const PUBLIC_CONTROLS = {
  passivity_sign: "BLOCKED_PASSIVITY_CERTIFICATE",
  kyp_or_energy: "BLOCKED_PASSIVITY_CERTIFICATE",
  budget: "BLOCKED_HYSTERESIS_BUDGET",
  taps_symmetry: "BLOCKED_ASYMMETRIC_TAPS",
  ops: "BLOCKED_HYSTERESIS_OPS_BUDGET",
  adjoint: "BLOCKED_ADJOINT",
  leak_future_y: "BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING",
  label_separation: "BLOCKED_SIMULATOR_MIXED_WITH_HARDWARE",
  replay_tamper: "BLOCKED_HYSTERESIS_REPLAY"
};
const RUTA_GUARDS = [
  "BLOCKED_OUTPUT_REQUIRED", "BLOCKED_OUTPUT_INSIDE_REPOSITORY",
  "BLOCKED_OUTPUT_NOT_DIRECTORY", "BLOCKED_PYTHON_ENV"
];

function requireBoundary(receipt) {
  for (const [key, value] of Object.entries(BOUNDARY)) assert.equal(receipt[key], value, key);
}

function readJson(dir, filename) {
  return JSON.parse(fs.readFileSync(path.join(dir, filename), "utf8"));
}

function writeJson(dir, filename, report) {
  fs.writeFileSync(path.join(dir, filename), JSON.stringify(report, null, 2) + "\n");
}

function exactKeys(value, expected) {
  assert.deepEqual(Object.keys(value).sort(), [...expected].sort());
}

function requirePolicy(policy) {
  requireBoundary(policy);
  assert.equal(policy.verdict, "BLOCKED_POLICY");
  assert.equal(policy.v31_verdict, POLICY_REASONS[0]);
  assert.equal(policy.governance_verdict, POLICY_REASONS[1]);
  assert.deepEqual([...policy.policy_blocking_reasons].sort(), [...POLICY_REASONS].sort());
}

function nodeReceipt(dir) {
  const policy = readJson(dir, "node-policy-input.json");
  requirePolicy(policy);
  const lines = fs.readFileSync(path.join(dir, "node-release.log"), "utf8").split(/\r?\n/u);
  const reports = lines.filter((line) => line.startsWith("{")).map((line) => JSON.parse(line));
  const profile = reports.find((row) => row.profiles?.node);
  const regression = reports.find((row) => row.mode === "legacy_exact_tuple_regression");
  requireBoundary(profile);
  requireBoundary(regression);
  assert.equal(profile.verdict, "PASS");
  assert.equal(regression.verdict, "LEGACY_EXACT_TUPLE_REGRESSION_PASS");
  assert.equal(regression.v35_passed, "6/6");
  assert.equal(regression.v31_verdict, POLICY_REASONS[0]);
  return { policy, legacy_regression: regression.verdict, v35_verdict: regression.v35_verdict };
}

function validateVetas(v, kernel) {
  requireBoundary(v);
  assert.equal(v.boundary, POLICY_BOUNDARY + " · internal_synthetic_controlled_experiment");
  assert.equal(v.verdict, "VETA2_VETA3_PASS");
  assert.equal(v.direct_mathlib, 94);
  assert.equal(v.files, 130);
  assert.equal(v.audited, 504);
  assert.equal(v.crlf, true);
  assert.equal(v.checked_kernel, kernel);
  assert.equal(v.checked_experiment, !kernel);
}

function leanReceipt(dir) {
  const coverage = readJson(dir, "lean-coverage.json");
  const audit = readJson(dir, "summary.json");
  requireBoundary(audit);
  assert.equal(coverage.passed, true);
  assert.equal(coverage.external_support_certified, false);
  assert.equal(coverage.public_lean_declarations, 1612);
  assert.equal(coverage.targets, 462);
  assert.deepEqual(coverage.counts, {
    EXACT_MATCH: 250, FINITE_OR_PARTIAL_KERNEL: 26, PENDING_MATHLIB: 170, EMPIRICAL_OR_PROTOCOL_BOUNDED: 16
  });
  assert.equal(audit.verdict, "PASS");
  assert.equal(audit.mode, "kernel-only");
  assert.equal(audit.modules.length, 130);
  assert.equal(audit.historical_v2_declarations_audited, 504);
  assert.ok(audit.modules.every((row) => row.cache_hit === false));
  exactKeys(audit.libraries, Object.keys(PUBLIC_DECLARATIONS));
  for (const [name, data] of Object.entries(audit.libraries)) {
    assert.equal(data.aggregate_audited, true);
    assert.equal(data.source_files, name === "QICNLean" ? 113 : 17);
    assert.equal(data.public_declarations, PUBLIC_DECLARATIONS[name]);
    assert.equal(data.kernel_symbols_audited, KERNEL_SYMBOLS[name]);
    assert.deepEqual([...data.axioms].sort(), AXIOMS);
  }
  return {
    vetas: readJson(dir, "vetas.json"), mode: audit.mode,
    syntactic_theorems_and_lemmas: coverage.public_lean_declarations,
    coverage_targets: coverage.targets,
    kernel_public_declarations: Object.fromEntries(Object.entries(audit.libraries)
      .map(([name, info]) => [name, info.public_declarations])),
    kernel_symbols_audited: Object.fromEntries(Object.entries(audit.libraries)
      .map(([name, info]) => [name, info.kernel_symbols_audited])),
    historical_v2_declarations_audited: audit.historical_v2_declarations_audited,
    sorry: audit.sorry, extra_axioms: audit.extra_axioms,
    axioms: [...new Set(Object.values(audit.libraries).flatMap((info) => info.axioms))].sort()
  };
}

function pythonReceipt(dir) {
  const ruta = readJson(dir, "ruta-a-public-input.json");
  requireBoundary(ruta);
  assert.equal(ruta.verdict, "PASS");
  return { vetas: readJson(dir, "vetas.json"), profile: ruta.profile, controls: Object.keys(ruta.controls).length, cli: Object.keys(ruta.cli).length,
    skipped_due_to_external_data: ruta.skipped_due_to_external_data,
    control_verdicts: ruta.controls, cli_verdicts: ruta.cli };
}

const COLLECT = { "node-canon": nodeReceipt, "lean-formal": leanReceipt, "python-controls": pythonReceipt };

function validateReceipt(job, receipt) {
  requireBoundary(receipt);
  assert.equal(receipt.job, job);
  assert.equal(receipt.verdict, "PASS");
  switch (job) {
    case "node-canon":
      requirePolicy(receipt.policy);
      assert.equal(receipt.legacy_regression, "LEGACY_EXACT_TUPLE_REGRESSION_PASS");
      assert.equal(receipt.v35_verdict, "V35 all legacy verification: PASS; passed=6/6");
      break;
    case "lean-formal":
      validateVetas(receipt.vetas, true);
      assert.equal(receipt.mode, "kernel-only");
      assert.equal(receipt.syntactic_theorems_and_lemmas, 1612);
      assert.equal(receipt.coverage_targets, 462);
      assert.deepEqual(receipt.kernel_public_declarations, PUBLIC_DECLARATIONS);
      assert.deepEqual(receipt.kernel_symbols_audited, KERNEL_SYMBOLS);
      assert.equal(receipt.historical_v2_declarations_audited, 504);
      assert.equal(receipt.sorry, 0);
      assert.equal(receipt.extra_axioms, 0);
      assert.deepEqual(receipt.axioms, AXIOMS);
      break;
    case "python-controls":
      validateVetas(receipt.vetas, false);
      assert.equal(receipt.profile, "public");
      assert.deepEqual(receipt.skipped_due_to_external_data, ["sha256"]);
      assert.equal(receipt.controls, 9);
      assert.equal(receipt.cli, 4);
      exactKeys(receipt.control_verdicts, Object.keys(PUBLIC_CONTROLS));
      exactKeys(receipt.cli_verdicts, RUTA_GUARDS);
      for (const [name, control] of Object.entries(receipt.control_verdicts)) {
        assert.equal(control.code, 2);
        assert.equal(control.verdict, PUBLIC_CONTROLS[name]);
        assert.match(control.log_sha256, /^[0-9a-f]{64}$/u);
      }
      for (const [verdict, guard] of Object.entries(receipt.cli_verdicts)) assert.deepEqual(guard, { code: 2, verdict });
      break;
  }
}

function render(report) {
  const { profiles } = report;
  const node = profiles["node-canon"].receipt;
  const lean = profiles["lean-formal"].receipt;
  const python = profiles["python-controls"].receipt;
  const describeCounts = (value) => "QICNLean " + value.QICNLean + ", QICNLeanV2 " + value.QICNLeanV2;
  return [
    "# QICN public verification",
    "", POLICY_BOUNDARY + " · internal_synthetic_controlled_experiment",
    "",
    "| Profile | Job result | Receipt |",
    "|---|---|---|",
    ...JOBS.map((job) => "| " + job + " | " + profiles[job].result + " | " + profiles[job].receipt_status + " |"),
    "",
    "- Policy: " + (node ? node.policy.verdict + " · " + node.policy.policy_blocking_reasons.join(" + ") : "UNAVAILABLE"),
    "- Lean syntactic theorems and lemmas: " + (lean?.syntactic_theorems_and_lemmas ?? "UNAVAILABLE"),
    "- Lean kernel public declarations: " + (lean ? describeCounts(lean.kernel_public_declarations) : "UNAVAILABLE"),
    "- Lean kernel symbols audited: " + (lean ? describeCounts(lean.kernel_symbols_audited) : "UNAVAILABLE"),
    "- Historical v2 declarations: " + (lean?.historical_v2_declarations_audited ?? "UNAVAILABLE"),
    "- skipped_due_to_external_data: " + (python ? JSON.stringify(python.skipped_due_to_external_data) : "UNAVAILABLE"),
    ...Object.entries(BOUNDARY).map(([name, value]) => "- " + name + "=" + value),
    ""
  ].join("\n");
}

function aggregate(dir, env) {
  let needs;
  try { needs = JSON.parse(env.QICN_CI_NEEDS); } catch { needs = {}; }
  const profiles = {};
  for (const job of JOBS) {
    const result = needs?.[job]?.result;
    const status = ["success", "failure", "cancelled", "skipped"].includes(result) ? result : "unknown";
    const profile = { result: status, receipt_status: "MISSING", receipt: null };
    if (fs.existsSync(path.join(dir, job + ".json"))) {
      try {
        const receipt = readJson(dir, job + ".json");
        validateReceipt(job, receipt);
        profile.receipt_status = "VERIFIED";
        profile.receipt = receipt;
      } catch {
        profile.receipt_status = "INVALID";
      }
    }
    profiles[job] = profile;
  }
  const passed = JOBS.every((job) => profiles[job].result === "success" && profiles[job].receipt_status === "VERIFIED");
  const report = { policy_boundary: POLICY_BOUNDARY, verdict: passed ? "PASS" : "FAIL", profiles, ...BOUNDARY };
  writeJson(dir, "ci-science-summary.json", report);
  if (env.GITHUB_STEP_SUMMARY) fs.appendFileSync(env.GITHUB_STEP_SUMMARY, render(report));
  console.log(JSON.stringify({ policy_boundary: POLICY_BOUNDARY, verdict: report.verdict, ...BOUNDARY }));
  return passed ? 0 : 1;
}

function main(args, env) {
  const [job, output] = args;
  if (args.length !== 2 || !output || (!JOBS.includes(job) && job !== "summary")) {
    throw new Error("Expected a CI receipt type and directory.");
  }
  const dir = path.resolve(output);
  fs.mkdirSync(dir, { recursive: true });
  if (job === "summary") return aggregate(dir, env);
  const receipt = { job, policy_boundary: POLICY_BOUNDARY, verdict: "PASS", ...COLLECT[job](dir), ...BOUNDARY };
  validateReceipt(job, receipt);
  writeJson(dir, job + ".json", receipt);
  console.log(JSON.stringify({ job, policy_boundary: POLICY_BOUNDARY, verdict: "PASS", ...BOUNDARY }));
  return 0;
}

if (require.main === module) {
  try {
    process.exitCode = main(process.argv.slice(2), process.env);
  } catch (error) {
    console.error(error.message);
    console.log(JSON.stringify({ verdict: "FAIL", ...BOUNDARY }));
    process.exitCode = 1;
  }
}
