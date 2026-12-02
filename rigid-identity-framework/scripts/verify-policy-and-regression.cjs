#!/usr/bin/env node
"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { FRAMEWORK, BOUNDARY, sha256, readJson, lfText, run, processSummary,
  withFrameworkSnapshot, parseFlags } = require("./lib/phase1b-runtime.cjs");

const MANIFEST = "docs/fixtures/EXTERNAL_SESSION_ZERO_SYNTHETIC_FIXTURE_v27.json";
const MANIFEST_SHA256 = "e00b315df688934186ca148dd043b0d9495957be586a7477457219028d832f6a";
const V31_REPORT = "docs/reports/SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v31.json";
const V35_REPORT = "docs/reports/V35_ALL_LEGACY_VERIFICATION.json";
const EXPECTED_V31 = "BLOCKED_FOUNDATION_FIRST_GATES";
const EXPECTED_REASONS = [
  "BLOCKED_AFFINE_LEAKAGE", "BLOCKED_MI_LEAKAGE_MILLER_MADOW", "BLOCKED_STRAW_MAN_RIVAL",
  "BLOCKED_TEMPORAL_DEPENDENCE_STRICT", "BLOCKED_TYPE_CONFUSION", "BLOCKED_CIRCULAR_CALIBRATION",
  "BLOCKED_BRIDGE_HYPOTHESES_UNVERIFIED", "BLOCKED_ESTIMATOR_UNVERIFIED", "BLOCKED_STRAW_MAN_RIVAL_VARIANCE"
];
const LEGACY_STEPS = ["verify:v25", "verify:v26", "verify:v27", "adjudicate:v28", "verify:v30", "verify:v31"];

// These manifests authenticate their two data inputs. Historical raw hashes are
// enforced in the snapshot even when a checkout rendered different line endings.
const MANIFEST_PINS = [
  ["docs/fixtures/EXTERNAL_SESSION_ZERO_SYNTHETIC_FIXTURE_v26.json", "4645cf2c8ab976cef98ebe93b2ba0f84594d93c5cf31c88a58faf6d011714708"],
  [MANIFEST, MANIFEST_SHA256]
];

function materializeExpectedBytes(snapshot, relative, expected) {
  const full = path.resolve(snapshot, relative);
  const local = path.relative(snapshot, full);
  if (!local.startsWith("docs" + path.sep + "fixtures" + path.sep) || !/^[a-f0-9]{64}$/u.test(expected)) {
    throw new Error("Invalid historical fixture reference.");
  }
  const current = fs.readFileSync(full);
  if (sha256(current) === expected) return false;
  const lf = lfText(current);
  const variants = lf === null ? [] : [lf, lf.replace(/\n/g, "\r\n")];
  const exact = variants.find((variant) => sha256(variant) === expected);
  if (exact === undefined) throw new Error("Historical fixture digest mismatch: " + relative);
  fs.writeFileSync(full, exact, "utf8");
  return true;
}

function executeLegacy() {
  return withFrameworkSnapshot("legacy-regression", (snapshot) => {
    const restored_line_endings = [];
    for (const [file, expected] of MANIFEST_PINS) {
      if (materializeExpectedBytes(snapshot, file, expected)) restored_line_endings.push(file);
      const manifest = readJson(path.join(snapshot, file));
      const references = [
        [manifest.dataset_path, manifest.dataset_sha256],
        [manifest.prediction_bundle.prediction_path, manifest.prediction_bundle.prediction_sha256]
      ];
      for (const [input, digest] of references) {
        if (materializeExpectedBytes(snapshot, input, digest)) restored_line_endings.push(input);
      }
    }

    const child = run(process.execPath, ["scripts/legacy/run-all-legacy-verifications.js"], snapshot,
      { ...process.env, QICN_GOVERNANCE_BLINDED: "true" });
    if (child.status !== 0) {
      const reportPath = path.join(snapshot, V35_REPORT);
      const report = fs.existsSync(reportPath) ? readJson(reportPath) : null;
      return { ok: false, details: processSummary(child), failed_step: report?.steps?.find((step) => !step.pass) ?? null };
    }
    const report = readJson(path.join(snapshot, V35_REPORT));
    if (report.result !== "PASS" || report.external_support_certified !== false
        || report.steps.length !== LEGACY_STEPS.length
        || !report.steps.every((step, index) => step.name === LEGACY_STEPS[index] && step.status === 0 && step.pass === true)) {
      return { ok: false, details: { reason: "V35_STEP_TUPLE_MISMATCH" } };
    }
    return {
      ok: true, v35_passed: "6/6", v35_verdict: child.stdout.trim(),
      restored_line_endings, v31: readJson(path.join(snapshot, V31_REPORT))
    };
  });
}

function evaluateRegression(v31, execution) {
  const failures = [];
  if (v31?.input_manifest !== MANIFEST) failures.push("V31_INPUT_MANIFEST_MISMATCH");
  if (v31?.provenance?.manifest_sha256 !== MANIFEST_SHA256) failures.push("V31_MANIFEST_SHA256_MISMATCH");
  if (v31?.verdict !== EXPECTED_V31) failures.push("V31_VERDICT_MISMATCH");
  const reasons = v31?.blocking_reasons;
  if (!Array.isArray(reasons) || reasons.length !== EXPECTED_REASONS.length
      || new Set(reasons).size !== EXPECTED_REASONS.length || !EXPECTED_REASONS.every((reason) => reasons.includes(reason))) {
    failures.push("V31_BLOCKING_REASON_SET_MISMATCH");
  }
  if (v31?.external_support_certified !== false) failures.push("V31_EXTERNAL_SUPPORT_BOUNDARY_MISMATCH");
  return {
    mode: "legacy_exact_tuple_regression",
    verdict: failures.length ? "LEGACY_EXACT_TUPLE_REGRESSION_FAIL" : "LEGACY_EXACT_TUPLE_REGRESSION_PASS",
    v35_passed: execution?.v35_passed ?? null, v35_verdict: execution?.v35_verdict ?? null,
    source: execution ? "isolated_legacy_run" : "supplied_report",
    restored_line_endings: execution?.restored_line_endings ?? [],
    v31_verdict: v31?.verdict ?? null, input_manifest: v31?.input_manifest ?? null,
    manifest_sha256: v31?.provenance?.manifest_sha256 ?? null,
    blocking_reasons: reasons ?? null, failures, ...BOUNDARY
  };
}

function readGovernance(registry) {
  const args = ["scripts/verify-human-veto-signature-v28.js", "--check-governance"];
  if (registry !== undefined) args.push("--registry=" + path.resolve(registry));
  const child = run(process.execPath, args);
  if (![0, 2].includes(child.status)) throw new Error(child.stderr.trim() || "Governance check could not execute.");
  const report = JSON.parse(child.stdout);
  if (typeof report.verdict !== "string" || (child.status === 2) !== report.verdict.startsWith("BLOCKED_")) {
    throw new Error("Invalid v28 governance report.");
  }
  return report;
}

function evaluateStrictPolicy(v31, governance, source = "isolated_legacy_run") {
  const policy_blocking_reasons = [];
  const v31_verdict = v31?.verdict ?? null;
  const governance_verdict = governance?.verdict ?? null;
  if (typeof v31_verdict === "string" && v31_verdict.startsWith("BLOCKED_")) {
    policy_blocking_reasons.push(v31_verdict);
  } else if (v31_verdict !== "INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY") {
    policy_blocking_reasons.push("INVALID_OR_UNRECOGNIZED_V31_VERDICT");
  }
  if (typeof governance_verdict === "string" && governance_verdict.startsWith("BLOCKED_")) {
    policy_blocking_reasons.push(governance_verdict);
  } else if (governance_verdict !== "REGISTERED_HUMAN_REVIEWER_AVAILABLE") {
    policy_blocking_reasons.push("INVALID_OR_UNRECOGNIZED_GOVERNANCE_VERDICT");
  }
  if (v31?.external_support_certified !== false || governance?.external_support_certified !== false) {
    policy_blocking_reasons.push("EXTERNAL_SUPPORT_BOUNDARY_VIOLATION");
  }
  return {
    mode: "strict_policy", verdict: policy_blocking_reasons.length ? "BLOCKED_POLICY" : "PASS", source,
    v31_verdict, governance_verdict, v31_blocking_reasons: v31?.blocking_reasons ?? null,
    policy_blocking_reasons, ...BOUNDARY
  };
}

function legacyRegression() {
  const evidence = executeLegacy();
  return evidence.ok ? { evidence, regression: evaluateRegression(evidence.v31, evidence) }
    : { evidence, regression: { mode: "legacy_exact_tuple_regression", verdict: "LEGACY_EXACT_TUPLE_REGRESSION_FAIL",
      failure: evidence, ...BOUNDARY } };
}

function main(argv) {
  let options;
  try {
    options = parseFlags(argv, { regression: "switch", "strict-policy": "switch", "v31-report": "value", registry: "value" });
    if (Boolean(options.regression) === Boolean(options["strict-policy"]) || (options.registry && !options["strict-policy"])) {
      throw new Error("Choose --regression or --strict-policy. --registry applies to strict policy.");
    }
  } catch {
    return cliFailure(null, "INVALID_CLI_OPTIONS");
  }
  const mode = options.regression ? "legacy_exact_tuple_regression" : "strict_policy";
  try {
    const input = options["v31-report"];
    const supplied = input !== undefined;
    const evidence = supplied ? { ok: true, v31: readJson(path.resolve(input)) } : executeLegacy();
    if (!evidence.ok) {
      console.log(JSON.stringify({ mode, verdict: "LEGACY_RUN_FAIL", ...evidence, ...BOUNDARY }));
      return 1;
    }
    if (options.regression) {
      const report = evaluateRegression(evidence.v31, supplied ? null : evidence);
      console.log(JSON.stringify(report));
      return report.failures.length === 0 ? 0 : 1;
    }
    const report = evaluateStrictPolicy(evidence.v31, readGovernance(options.registry),
      supplied ? "external_supplied_report" : "isolated_legacy_run");
    console.log(JSON.stringify(report));
    return report.verdict === "BLOCKED_POLICY" ? 2 : 0;
  } catch (error) {
    if (error.code === "ENOENT") return cliFailure(mode, "REPORT_FILE_NOT_FOUND");
    if (error instanceof SyntaxError) return cliFailure(mode, "INVALID_JSON_REPORT");
    return cliFailure(mode, "VERIFICATION_ERROR");
  }
}

function cliFailure(mode, reason) {
  console.log(JSON.stringify({ mode, verdict: "FAIL", reason, ...BOUNDARY }));
  return 1;
}

if (require.main === module) process.exitCode = main(process.argv.slice(2));

module.exports = { V31_REPORT, executeLegacy, legacyRegression, evaluateRegression, evaluateStrictPolicy, readGovernance };
