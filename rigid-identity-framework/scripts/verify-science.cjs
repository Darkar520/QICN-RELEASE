#!/usr/bin/env node
"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { FRAMEWORK, BOUNDARY, run, npmRun, processSummary, withFrameworkSnapshot, parseFlags } = require("./lib/phase1b-runtime.cjs");
const { legacyRegression, evaluateStrictPolicy, readGovernance } = require("./verify-policy-and-regression.cjs");

const PROFILE_NAMES = ["node", "python", "lean"];
const PYTHON_CONTROLS = ["verify_ruta_a_controls.py", "verify_closed_loop_hysteresis_controls.py", "verify_camino_a2.py"];

function nodeStep(file, argv = []) {
  return run(process.execPath, ["scripts/" + file, ...argv]);
}

function governanceStatus(report) {
  if (report === undefined) {
    return { status: "NOT_EVALUATED", verdict: null, registered_human_reviewers: null, ...BOUNDARY };
  }
  return { ...report, status: report.verdict.startsWith("BLOCKED_") ? "BLOCKED_POLICY" : "PASS" };
}

function runNodeProfile(allowDetachedArchive) {
  const cases = [
    ["verify:v1:node", () => npmRun("verify:v1:node")],
    ["semantic_inflation", () => nodeStep("audit-semantic-inflation.js", ["--check"])],
    ["tamper_preregistration", () => nodeStep("tamper-inject.js", ["--self-test"])],
    ["v27_veto_self_test", () => nodeStep("verify-human-veto-signature-v27.js", ["--self-test"])],
    ["v28_veto_self_test", () => nodeStep("verify-human-veto-signature-v28.js", ["--self-test"])]
  ];
  const steps = Object.fromEntries(cases.map(([name, invoke]) => [name, processSummary(invoke())]));
  const flags = allowDetachedArchive ? ["--allow-detached-archive"] : [];
  const result = nodeStep("verify-conservation-postmerge.cjs", flags);
  let conservation;
  try {
    const report = JSON.parse(result.stdout);
    conservation = {
      exit: result.status, verdict: report.verdict, ancestry: report.ancestry,
      tracked_immutable: report.tracked_immutable, authorized_upgrades: report.authorized_upgrades,
      exact_disk_matches: report.exact_disk_matches, lf_normalized_matches: report.lf_normalized_matches,
      untracked_monolithic_verified: report.untracked_monolithic_verified,
      untracked_monolithic_not_present: report.untracked_monolithic_not_present, failures: report.failures
    };
  } catch {
    conservation = { ...processSummary(result), verdict: "INVALID_CONSERVATION_REPORT", exit: 1 };
  }
  steps.conservation = conservation;
  let governance;
  try {
    governance = governanceStatus(readGovernance());
  } catch (error) {
    return { status: "FAIL", steps, governance: governanceStatus(), governance_error: error.code ?? error.message };
  }

  return {
    status: Object.values(steps).every((result) => result.exit === 0) ? "PASS" : "FAIL",
    steps,
    governance
  };
}

function pythonEnvironment() {
  return { ...process.env, PYTHONPATH: "", PYTHONDONTWRITEBYTECODE: "1", PYTHONUTF8: "1" };
}

function runPythonProfile() {
  const python = process.env.QICN_PHASE1A_BASE_PYTHON || (process.platform === "win32" ? "python" : "python3");
  const env = pythonEnvironment();
  const probe = run(python, ["-S", "-B", "-c", "import sys; print(sys.version.split()[0])"], FRAMEWORK, env);
  if (probe.error?.code === "ENOENT") return { status: "NOT_RUN", reason: "PYTHON_UNAVAILABLE" };
  if (probe.status !== 0) return { status: "NOT_RUN", reason: "PYTHON_UNAVAILABLE", probe: processSummary(probe) };

  return withFrameworkSnapshot("python-profile", (snapshot) => {
    const steps = {};
    for (const script of ["verify-math-regressions.py", "verify-prose-sync.py", "verify-lean-coverage.py"]) {
      steps[script] = processSummary(run(python, ["-B", "scripts/" + script], snapshot, env));
    }
    for (const script of PYTHON_CONTROLS) {
      const child = run(python, ["-S", "-B", path.join("scripts", "paso4b", script)], snapshot, env);
      const passed = child.status === 2 && /^BLOCKED_PYTHON_ENV\r?\n$/u.test(child.stdout) && child.stderr === "";
      steps[script] = { ...processSummary(child), verdict: passed ? "BLOCKED_PYTHON_ENV" : "F10_CONTRACT_MISMATCH", passed };
    }
    const passed = Object.values(steps).every((step) => step.passed ?? step.exit === 0);
    return { status: passed ? "PASS" : "FAIL", python_version: probe.stdout.trim(), steps };
  });
}


function resolveNativeExecutable(name, override) {
  const command = override || name;
  const candidates = path.isAbsolute(command) || /[\\/]/u.test(command)
    ? [path.resolve(command)]
    : (process.env.PATH || "").split(path.delimiter).filter(Boolean).map((dir) => path.join(dir, command));
  for (const stem of candidates) {
    const names = process.platform === "win32" && !path.extname(stem) ? [stem + ".exe", stem] : [stem];
    for (const candidate of names) {
      try {
        if (!fs.statSync(candidate).isFile()) continue;
        fs.accessSync(candidate, fs.constants.X_OK);
        return candidate;
      } catch {
        // Continue through PATH if an executable is absent or inaccessible.
      }
    }
  }
  return null;
}

function runLeanProfile(options) {
  const inherited = pythonEnvironment();
  const wsl = process.platform === "win32" && inherited.QICN_V2_WSL_LEAN_DIR && inherited.QICN_V2_LAKE;
  const nativeRequested = inherited.QICN_LEAN_EXE && inherited.QICN_LAKE_EXE;
  if (!wsl || nativeRequested) {
    const lean = resolveNativeExecutable("lean", inherited.QICN_LEAN_EXE);
    const lake = resolveNativeExecutable("lake", inherited.QICN_LAKE_EXE);
    if (!lean || !lake) return { status: "NOT_RUN", reason: "LEAN_TOOLCHAIN_UNAVAILABLE" };
    if (process.platform === "win32" && !wsl) {
      return { status: "NOT_RUN", reason: "LEAN_WRAPPER_REQUIRED" };
    }
    inherited.QICN_LEAN_EXE = lean;
    inherited.QICN_LAKE_EXE = lake;
  }
  const python = process.env.QICN_PHASE1A_BASE_PYTHON || (process.platform === "win32" ? "python" : "python3");
  const command = ["-B", "scripts/verify-lean.py"];
  if (options["lean-kernel-only"]) command.push("--kernel-only");
  if (options["lean-resume"]) command.push("--resume");
  if (options["lean-receipt-dir"]) command.push("--receipt-dir", options["lean-receipt-dir"]);
  const child = run(python, command, FRAMEWORK, inherited);
  try {
    const result = JSON.parse(child.stdout);
    return { ...result, status: child.status === 0 && result.verdict === "PASS" ? "PASS" : "FAIL", exit: child.status };
  } catch {
    return { status: "FAIL", reason: "LEAN_AUDITOR_REPORT_INVALID", ...processSummary(child) };
  }
}


function main(argv) {
  let report;
  try {
    const options = parseFlags(argv, { profiles: "value", "require-all": "switch",
      "strict-policy": "switch", "allow-detached-archive": "switch",
      "lean-kernel-only": "switch", "lean-resume": "switch", "lean-receipt-dir": "value" });
    const selected = options.profiles === undefined ? PROFILE_NAMES : options.profiles.split(",");
    if (!selected.every((profile) => PROFILE_NAMES.includes(profile)) || new Set(selected).size !== selected.length) {
      throw new Error("Select a unique comma-separated list from node, python, lean.");
    }
    const leanOptions = ["lean-kernel-only", "lean-resume", "lean-receipt-dir"];
    if (!selected.includes("lean") && leanOptions.some((name) => Object.hasOwn(options, name))) {
      throw new Error("Lean options require the lean profile.");
    }
    if (options["lean-resume"] && !options["lean-receipt-dir"]) {
      throw new Error("--lean-resume requires --lean-receipt-dir.");
    }
    const allowArchive = options["allow-detached-archive"] || process.env.QICN_CONTAINER_REPLICATION === "true";
    const profiles = {};
    for (const profile of selected) {
      try {
        if (profile === "node") profiles.node = runNodeProfile(allowArchive);
        if (profile === "python") profiles.python = runPythonProfile();
        if (profile === "lean") profiles.lean = runLeanProfile(options);
      } catch (error) {
        profiles[profile] = { status: "FAIL", error: error.code ?? error.message };
      }
    }

    const includeLegacy = options.profiles === undefined || options["strict-policy"];
    const governance = profiles.node?.governance ?? governanceStatus(includeLegacy ? readGovernance() : undefined);
    let legacy_regression;
    let policy;
    if (includeLegacy) {
      const legacy = legacyRegression();
      legacy_regression = legacy.regression;
      if (legacy.evidence.ok) policy = evaluateStrictPolicy(legacy.evidence.v31, governance);
    }

    const profileFailed = Object.values(profiles).some((profile) =>
      profile.status === "FAIL" || (options["require-all"] && profile.status === "NOT_RUN"));
    const legacyFailed = includeLegacy && legacy_regression.verdict !== "LEGACY_EXACT_TUPLE_REGRESSION_PASS";
    const blocked = options["strict-policy"] && policy?.verdict === "BLOCKED_POLICY";
    report = { verdict: profileFailed || legacyFailed ? "FAIL" : blocked ? "BLOCKED_POLICY" : "PASS",
      profiles, governance, legacy_regression, policy, ...BOUNDARY };
  } catch (error) {
    report = { verdict: "FAIL", error: error.code ?? error.message, governance: governanceStatus(), ...BOUNDARY };
  }
  console.log(JSON.stringify(report));
  if (report.verdict === "BLOCKED_POLICY") return 2;
  return report.verdict === "PASS" ? 0 : 1;
}

if (require.main === module) process.exitCode = main(process.argv.slice(2));
