"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { FRAMEWORK, BOUNDARY, run, readJson, withTemporaryDirectory } = require("./lib/phase1b-runtime.cjs");

const AUDITOR = path.join(FRAMEWORK, "scripts", "verify-lean.py");
const SCIENCE = path.join(FRAMEWORK, "scripts", "verify-science.cjs");
const python = process.env.QICN_PHASE1A_BASE_PYTHON || (process.platform === "win32" ? "python" : "python3");
let checks = 0;

function json(child, exit) {
  assert.equal(child.error, undefined);
  assert.equal(child.status, exit, [child.stdout, child.stderr].join("\n"));
  const result = JSON.parse(child.stdout);
  for (const [key, expected] of Object.entries(BOUNDARY)) assert.equal(result[key], expected, key);
  return result;
}

function record(check, verdict, details = {}) {
  checks += 1;
  console.log(JSON.stringify({ check, verdict, ...details }));
}

function guards(work) {
  const invoke = (...args) => run(python, ["-B", AUDITOR, ...args]);
  const unknown = json(invoke("--unknown"), 1);
  assert.equal(unknown.failure_classification, "CLI_ERROR");
  record("unknown_auditor_option", unknown.failure_classification);
  const inside = json(invoke("--receipt-dir", path.join(FRAMEWORK, "scripts", "never-create-lean-receipts")), 1);
  assert.equal(inside.reason, "RECEIPTS_INSIDE_REPOSITORY");
  record("receipt_inside_repository", inside.reason);
  const cacheInside = json(invoke("--prepare-packages-dir", path.join(FRAMEWORK, "lean", "never-create-packages")), 1);
  assert.equal(cacheInside.reason, "PACKAGES_INSIDE_REPOSITORY");
  record("packages_inside_repository", cacheInside.reason);
  for (const flag of ["--resume", "--fetch-cache"]) {
    const cacheConflict = json(invoke("--prepare-packages-dir", path.join(work, "never-create-packages"), flag), 1);
    assert.equal(cacheConflict.failure_classification, "CLI_ERROR");
    assert.match(cacheConflict.reason, /cannot be combined/);
    assert.ok(!fs.existsSync(path.join(work, "never-create-packages")));
    record("packages_conflicting_mode", cacheConflict.failure_classification, { flag });
  }
  const science = (...args) => run(process.execPath, [SCIENCE, ...args]);
  assert.equal(json(science("--unknown"), 1).verdict, "FAIL");
  record("unknown_science_option", "FAIL");

  const noLean = Object.fromEntries(Object.entries(process.env)
    .filter(([key]) => !/^path$|^QICN_V2_|^QICN_(LEAN|LAKE)_EXE$/iu.test(key)));
  noLean.PATH = work;
  for (const [strict, exit, verdict] of [[false, 0, "PASS"], [true, 1, "FAIL"]]) {
    const options = strict ? ["--require-all"] : [];
    const report = json(run(process.execPath, [SCIENCE, "--profiles=lean", ...options], FRAMEWORK, noLean), exit);
    assert.equal(report.verdict, verdict);
    assert.deepEqual(report.profiles.lean, { status: "NOT_RUN", reason: "LEAN_TOOLCHAIN_UNAVAILABLE" });
    record(strict ? "lean_required_without_toolchain" : "lean_without_toolchain",
      verdict, { exit, reason: report.profiles.lean.reason });
  }
}

const abortFixture = 'import importlib.util, json, os, sys\n'
  + 'from pathlib import Path\n'
  + 'spec = importlib.util.spec_from_file_location("audit", sys.argv[1])\n'
  + 'audit = importlib.util.module_from_spec(spec)\n'
  + 'spec.loader.exec_module(audit)\n'
  + 'work = Path(sys.argv[2])\n'
  + 'child = "import sys; print(sys.argv[1], file=sys.stderr); sys.exit(137)"\n'
  + 'try:\n'
  + '    audit.run([sys.executable, "-c", child, sys.argv[3]], work, os.environ,\n'
  + '              work / "controlled-child.log", kind="PROOF_ERROR")\n'
  + 'except audit.AuditFailure as exc:\n'
  + '    print(json.dumps({"verdict": exc.kind, **audit.BOUNDARY}))\n'
  + '    sys.exit(exc.exit_code)\n';

function aborts(work) {
  for (const [output, verdict] of [
    ["INTERNAL PANIC: out of memory", "HOST_OOM_CONFIRMED"],
    ["terminated without an OOM diagnostic", "UNCLASSIFIED_SIGNAL_ABORT"]
  ]) {
    const child = run(python, ["-B", "-c", abortFixture, AUDITOR, work, output]);
    assert.equal(json(child, 137).verdict, verdict);
    record("controlled_process_abort", verdict, { exit: 137 });
  }
}

function receiptControls(work) {
  const root = path.join(work, "fixture");
  const library = path.join(root, "QICNLean");
  const receipts = path.join(work, "receipts");
  fs.mkdirSync(library, { recursive: true });
  fs.writeFileSync(path.join(root, "lean-toolchain"), "leanprover/lean4:v4.31.0\n");
  fs.writeFileSync(path.join(root, "lakefile.toml"), 'name = "QICNLean"\n[[lean_lib]]\nname = "QICNLean"\n');
  fs.writeFileSync(path.join(root, "lake-manifest.json"), JSON.stringify({ version: "1.2.0", packages: [] }));
  fs.writeFileSync(path.join(root, "QICNLean.lean"), "import QICNLean.Dependent\n");
  const base = path.join(library, "Base.lean");
  const dependent = path.join(library, "Dependent.lean");
  fs.writeFileSync(base, "/- Nested /- sorryAx -/ comment -/\ntheorem fixtureBase : True := trivial\n"
    + "theorem fixturePrime' : True := trivial\n");
  const dependentSource = "import QICNLean.Base\ntheorem fixtureDependent : True := fixtureBase\n";
  fs.writeFileSync(dependent, dependentSource);

  const cache = path.join(work, "external-packages");
  for (const expected of ["PREPARED_VERIFIED", "REUSED_VERIFIED"]) {
    const child = run(python, ["-B", AUDITOR, "--project", root, "--libraries=QICNLean", "--prepare-packages-dir", cache]);
    const report = json(child, 0);
    assert.equal(report.verdict, "PASS");
    assert.equal(report.cache_status, expected);
    assert.deepEqual(report.mathlib_imports, []);
    assert.ok(!fs.existsSync(path.join(root, ".lake")));
    record("external_cache_without_dependencies", expected);
  }

  function audit(extra = [], exit = 0) {
    const result = run(python, ["-B", AUDITOR, "--project", root, "--libraries=QICNLean",
      "--kernel-only", "--receipt-dir", receipts, ...extra]);
    return json(result, exit);
  }

  function checkCache(label, flags, hit) {
    const report = audit(flags);
    assert.equal(report.verdict, "PASS");
    assert.deepEqual(report.modules.map((row) => [row.module, row.cache_hit]), [
      ["QICNLean.Base", hit], ["QICNLean.Dependent", hit], ["QICNLean", hit]
    ]);
    assert.equal(report.libraries.QICNLean.public_declarations, 3);
    record(label, report.verdict, { module_receipts: report.modules });
    return report;
  }

  const initial = checkCache("clean_kernel_build", [], false);
  assert.deepEqual(readJson(path.join(receipts, "QICNLean.Base.receipt.json"))
    .axioms_by_declaration["fixturePrime'"], []);
  record("apostrophe_in_audited_name", "PASS");
  assert.deepEqual(checkCache("resume_uses_verified_receipts", ["--resume"], true).modules,
    initial.modules.map((row) => ({ ...row, cache_hit: true })));
  fs.appendFileSync(base, "\n-- Source digest changes. The theorem type stays the same.\n");
  const sourceMutation = checkCache("source_change_invalidates_dependents", ["--resume"], false);
  assert.notEqual(sourceMutation.modules[0].receipt_sha256, initial.modules[0].receipt_sha256);
  assert.notEqual(sourceMutation.modules[1].receipt_sha256, initial.modules[1].receipt_sha256);
  assert.equal(readJson(path.join(receipts, "QICNLean.Dependent.receipt.json"))
    .dependency_receipts["QICNLean.Base"], sourceMutation.modules[0].receipt_sha256);
  fs.appendFileSync(path.join(receipts, "objects", "QICNLean.Base.olean"), Buffer.from([0]));
  checkCache("object_change_invalidates_dependents", ["--resume"], false);
  checkCache("fresh_runs_ignore_existing_receipts", [], false);

  fs.appendFileSync(dependent, "\ntheorem fixtureInvalid : False := by trivial\n");
  const proofError = audit(["--resume"], 1);
  assert.equal(proofError.failure_classification, "PROOF_ERROR");
  assert.equal(proofError.failed_module, "QICNLean.Dependent");
  assert.deepEqual(proofError.modules.map((row) => [row.module, row.cache_hit]), [["QICNLean.Base", true]]);
  assert.ok(fs.existsSync(path.join(receipts, "QICNLean.Base.receipt.json")));
  record("invalid_proof_preserves_predecessor", proofError.failure_classification, { module: proofError.failed_module });

  fs.appendFileSync(dependent, "\naxiom fixtureForbiddenAxiom : False\n");
  const forbidden = audit(["--resume"], 1);
  assert.equal(forbidden.reason, "FORBIDDEN_LEAN_TOKEN_axiom");
  record("new_axiom_forbidden", forbidden.failure_classification, { reason: forbidden.reason });
  for (const token of ["sorryAx", "_root_.sorryAx"]) {
    fs.writeFileSync(dependent, dependentSource + "\nprivate theorem fixtureUnsafeProof : False := " + token + " False true\n");
    const report = audit(["--resume"], 1);
    assert.equal(report.failure_classification, "PROOF_ERROR");
    assert.equal(report.reason, "FORBIDDEN_LEAN_TOKEN_sorryAx");
    assert.equal(report.failed_module, "QICNLean.Dependent");
    record("private_sorryAx_forbidden", report.failure_classification, { token, reason: report.reason });
  }
}

try {
  assert.equal(process.argv.length, 2, "Unexpected test option");
  withTemporaryDirectory("qicn-phase1c-lean-", (work) => {
    guards(work);
    aborts(work);
    receiptControls(work);
  });
  console.log(JSON.stringify({ verdict: "PHASE_1C_LEAN_PASS", checks, ...BOUNDARY }));
} catch (error) {
  console.error(error.message);
  console.log(JSON.stringify({ verdict: "PHASE_1C_LEAN_FAIL", checks, ...BOUNDARY }));
  process.exitCode = 1;
}
