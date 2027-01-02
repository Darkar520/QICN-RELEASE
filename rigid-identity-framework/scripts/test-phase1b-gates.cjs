"use strict";

const POLICY_BOUNDARY = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { FRAMEWORK, REPO, BOUNDARY, sha256, readJson, lfText, run, npmRun, withTemporaryDirectory, withFrameworkSnapshot } = require("./lib/phase1b-runtime.cjs");
const { V31_REPORT } = require("./verify-policy-and-regression.cjs");
const { INVENTORY } = require("./verify-conservation-postmerge.cjs");

const FROZEN_FILES = [
  "docs/fixtures/TRUSTED_KEYS_REGISTRY_v27.json",
  "docs/reports/HUMAN_VETO_SIGNATURE_SELF_TEST_v27.json",
  V31_REPORT,
  "docs/reports/V35_ALL_LEGACY_VERIFICATION.json",
  "docs/reports/HUMAN_VETO_SIGNATURE_SELF_TEST_v26.json",
  "scripts/external-session-zero-adjudicator-v31.js",
  "scripts/legacy/run-all-legacy-verifications.js"
];

const POLICY_SCRIPT = "verify-policy-and-regression.cjs";
const CONSERVATION_SCRIPT = "verify-conservation-postmerge.cjs";
const SCIENCE_SCRIPT = "verify-science.cjs";
const RAW_V31 = "BLOCKED_FOUNDATION_FIRST_GATES";
const RAW_GOVERNANCE = "BLOCKED_NO_REGISTERED_HUMAN_REVIEWER";
const controls = [];

function capture(result, expected, description) {
  assert.equal(result.error, undefined, description);
  assert.equal(result.status, expected, description + "\n" + result.stdout + result.stderr);
  return result.stdout;
}

function node(file, args, exit) {
  return capture(run(process.execPath, ["scripts/" + file, ...args]), exit, file + " " + args.join(" "));
}

function npm(name) {
  return capture(npmRun(name), 0, name).split(/\r?\n/u)
    .filter((line) => line.startsWith("{")).map((line) => JSON.parse(line));
}

function record(name, exit, verdict, details = {}) {
  const receipt = { name, exit, verdict, ...details };
  controls.push(receipt);
  console.log(JSON.stringify(receipt));
}

function state() {
  const git = run("git", ["status", "--short", "--untracked-files=all"], REPO);
  return {
    status: capture(git, 0, "git status"),
    tracked_sha256: Object.fromEntries(FROZEN_FILES.map((file) =>
      [file, sha256(fs.readFileSync(path.join(FRAMEWORK, file)))]))
  };
}

function verifyBoundary(record) {
  for (const [key, expected] of Object.entries(BOUNDARY)) assert.equal(record[key], expected, key);
}

function evaluateFixture(dir) {
  const baseline = readJson(path.join(FRAMEWORK, V31_REPORT));
  const input = path.join(dir, "v31.json");
  const arg = "--v31-report=" + input;
  fs.writeFileSync(input, JSON.stringify(baseline));
  const regression = JSON.parse(node(POLICY_SCRIPT, ["--regression", arg], 0));
  assert.equal(regression.verdict, "LEGACY_EXACT_TUPLE_REGRESSION_PASS");
  assert.equal(regression.v31_verdict, RAW_V31);
  assert.equal(regression.v35_passed, null);
  assert.equal(regression.blocking_reasons.length, 9);
  verifyBoundary(regression);
  record("exact_regression_same_fixture", 0, regression.verdict, { v31_verdict: regression.v31_verdict });

  const strict = JSON.parse(node(POLICY_SCRIPT, ["--strict-policy", arg], 2));
  assert.equal(strict.verdict, "BLOCKED_POLICY");
  assert.equal(strict.source, "external_supplied_report");
  assert.deepEqual(strict.policy_blocking_reasons, [RAW_V31, RAW_GOVERNANCE]);
  verifyBoundary(strict);
  record("strict_same_fixture", 2, strict.verdict, { source: strict.source, raw_verdicts: strict.policy_blocking_reasons });

  for (const [name, blocking_reasons] of [
    ["reordered_reasons", [...baseline.blocking_reasons].reverse()],
    ["extra_reason", [...baseline.blocking_reasons, "BLOCKED_PHASE1B_FIXTURE_EXTRA"]],
    ["missing_reason", baseline.blocking_reasons.slice(1)],
    ["duplicate_reason", [...baseline.blocking_reasons.slice(1), baseline.blocking_reasons.at(-1)]]
  ]) {
    fs.writeFileSync(input, JSON.stringify({ ...baseline, blocking_reasons }));
    const expected = name === "reordered_reasons" ? 0 : 1;
    const report = JSON.parse(node(POLICY_SCRIPT, ["--regression", arg], expected));
    assert.deepEqual(report.failures, expected ? ["V31_BLOCKING_REASON_SET_MISMATCH"] : []);
    record(name, expected, report.verdict, { failures: report.failures });
  }
  fs.writeFileSync(input, JSON.stringify({ ...baseline, external_support_certified: true }));
  const boundary = JSON.parse(node(POLICY_SCRIPT, ["--strict-policy", arg], 2));
  assert.ok(boundary.policy_blocking_reasons.includes("EXTERNAL_SUPPORT_BOUNDARY_VIOLATION"));
  record("unexpected_certification_flag", 2, boundary.verdict, { raw_verdicts: boundary.policy_blocking_reasons });

  fs.writeFileSync(input, "{\n");
  for (const [args, reason] of [
    [["--strict-policy", "--v31-report=" + path.join(dir, "missing.json")], "REPORT_FILE_NOT_FOUND"],
    [["--strict-policy", arg], "INVALID_JSON_REPORT"],
    [["--strict-policy", "--unknown"], "INVALID_CLI_OPTIONS"]
  ]) {
    const child = run(process.execPath, ["scripts/" + POLICY_SCRIPT, ...args]);
    const report = JSON.parse(capture(child, 1, reason));
    assert.equal(child.stderr, "");
    assert.equal(report.verdict, "FAIL");
    assert.equal(report.reason, reason);
    assert.ok(!child.stdout.includes(dir));
    verifyBoundary(report);
    record("policy_cli_error", 1, report.verdict, { reason });
  }
}

function conservation(dir) {
  const local = JSON.parse(node(CONSERVATION_SCRIPT, [], 0));
  assert.equal(local.verdict, "POSTMERGE_CONSERVATION_PASS");
  assert.equal(local.ancestry, "VERIFIED_ANCESTORS");
  assert.deepEqual([local.tracked_immutable, local.authorized_upgrades], [420, 15]);
  const pins = require("./lib/phase1b-conservation-pins.json");
  assert.equal(pins.paper4_paper10_revision, "256de5ad7aeab5f75c2934b13ed68e52d81972ad");
  assert.equal(pins.veta5_revision, "c59808f0b0c464135975cd0a99e1d625ebab8d44");
  assert.equal(pins.veta4_revision, "b4d0df6871848e02612a063b24177bf406e8699b");
  assert.equal(pins.veta1_revision, "0b493f4567dd195dc41ecbdab7c94173cf4fa8df");
  assert.equal(pins.veta2_veta3_revision, "026574caa479f7593b3b6743b3610d605bcf26c3");
  assert.equal(pins.p2_p3_p4_revision, "9fa12ba8a074f37ad3086649b7d46adec4b2c475");
  assert.equal(pins.schema, "qicn.phase1b.conservation-pins.v14");
  assert.equal(pins.lote_ab_revision, "a281c480c184c0e03512e1eecd29ab8f9ddec3ac");
  assert.equal(pins.p1_paper1_basecore_revision, "2552a8cab82ed63f2c6330b440082add591f85bd");
  assert.equal(pins.p0cd_revision, "2769f0f07b7279425512421032f417e0b26dcbf2");
  assert.equal(pins.p0ab_revision, "0a13d17daca27bcc69b551c94de80d35526bf5d5");
  assert.equal(pins.phaseM_revision, "2f56ac7adcfb9f2a51c43e1393ea3510e71d1ef6");
  assert.equal(pins.phase1_revision, "7e0e104232fc4406837cee32f64df6e7e5e060db");
  assert.equal(local.authorized_phase1_upgrades.length, 5);
  assert.equal(local.authorized_phase2_upgrades.length, 5);
  assert.equal(pins.phase2a_revision, "8a85b5fd57b265350ab72d9481b11214282b147c");
  assert.equal(local.authorized_p2_p3_p4_upgrades.length, 3);
  for (const { path: file, status, ...pin } of local.authorized_p2_p3_p4_upgrades) {
    assert.deepEqual(pin, pins.authorized_p2_p3_p4_upgrades[file]);
    const previous = pins.authorized_paper4_paper10_upgrades[file];
    assert.equal(pin.previous_git_sha256, previous.approved_git_sha256);
    assert.equal(pin.previous_disk_sha256, previous.approved_disk_sha256);
    assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
  }
  assert.equal(local.authorized_paper4_paper10_upgrades.length, 4);
  const historical = readJson(path.join(REPO, INVENTORY)).files;
  for (const { path: file, status, ...pin } of local.authorized_paper4_paper10_upgrades) {
    assert.deepEqual(pin, pins.authorized_paper4_paper10_upgrades[file]);
    const previous = pins.authorized_lote_ab_upgrades[file];
    assert.equal(pin.previous_disk_sha256, previous?.approved_disk_sha256 ?? historical[file]);
    assert.equal(pin.previous_git_sha256, previous?.approved_git_sha256 ?? pins.historical_lf_variants[file]);
    assert.equal(pin.approved_disk_sha256, pin.approved_git_sha256);
    assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
  }
  assert.equal(local.authorized_phaseM_lote1_upgrades.length, 3);
  assert.equal(local.authorized_p0ab_upgrades.length, 3);
  for (const { path: file, status, ...pin } of local.authorized_p0ab_upgrades) {
    assert.deepEqual(pin, pins.authorized_p0ab_upgrades[file]);
    const previous = pins.authorized_phaseM_lote1_upgrades[file];
    assert.equal(pin.previous_disk_sha256, previous.approved_disk_sha256);
    assert.equal(pin.previous_git_sha256, previous.approved_git_sha256);
    assert.equal(pin.approved_disk_sha256, pin.approved_git_sha256);
    assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
  }
  assert.equal(local.authorized_p0cd_upgrades.length, 3);
  for (const { path: file, status, ...pin } of local.authorized_p0cd_upgrades) {
    assert.deepEqual(pin, pins.authorized_p0cd_upgrades[file]);
    const previous = pins.authorized_p0ab_upgrades[file];
    assert.equal(pin.previous_disk_sha256, previous.approved_disk_sha256);
    assert.equal(pin.previous_git_sha256, previous.approved_git_sha256);
    assert.equal(pin.approved_disk_sha256, pin.approved_git_sha256);
    assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
  }
  assert.equal(local.authorized_p1_paper1_basecore_upgrades.length, 3);
  for (const { path: file, status, ...pin } of local.authorized_p1_paper1_basecore_upgrades) {
    assert.deepEqual(pin, pins.authorized_p1_paper1_basecore_upgrades[file]);
    const previous = pins.authorized_p0cd_upgrades[file];
    assert.equal(pin.previous_disk_sha256, previous.approved_disk_sha256);
    assert.equal(pin.previous_git_sha256, previous.approved_git_sha256);
    assert.equal(pin.approved_disk_sha256, pin.approved_git_sha256);
    assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
  }
  assert.equal(local.authorized_lote_ab_upgrades.length, 3);
  for (const { path: file, status, ...pin } of local.authorized_lote_ab_upgrades) {
    assert.deepEqual(pin, pins.authorized_lote_ab_upgrades[file]);
    const previous = pins.authorized_p1_paper1_basecore_upgrades[file];
    assert.equal(pin.previous_disk_sha256, previous.approved_disk_sha256);
    assert.equal(pin.previous_git_sha256, previous.approved_git_sha256);
    assert.equal(pin.approved_disk_sha256, pin.approved_git_sha256);
    assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
  }
  for (const { path: file, status, ...pin } of local.authorized_phaseM_lote1_upgrades) {
    assert.deepEqual(pin, pins.authorized_phaseM_lote1_upgrades[file]);
    assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
    if (pins.authorized_phase2_upgrades[file]) {
      assert.equal(pin.previous_git_sha256, pins.authorized_phase2_upgrades[file].approved_git_sha256);
    }
  }
  for (const { path: file, status, ...pin } of local.authorized_phase2_upgrades) {
    assert.deepEqual(pin, pins.authorized_phase2_upgrades[file]);
    assert.equal(pin.approved_disk_sha256, pin.approved_git_sha256);
    assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
  }
  assert.equal(local.exact_disk_matches + local.lf_normalized_matches, 435);
  const inventory = historical;
  const generated = Object.keys(inventory).filter((file) => file.includes("/monolithic/build/sections/"));
  const verified = generated.filter((file) => fs.existsSync(path.join(REPO, file))).length;
  assert.equal(local.untracked_monolithic_verified, verified);
  assert.equal(local.untracked_monolithic_not_present, 12 - verified);
  record("live_conservation", 0, local.verdict, {
    ancestry: local.ancestry, tracked_immutable: 420, authorized_upgrades: 15,
    exact_disk_matches: local.exact_disk_matches, lf_normalized_matches: local.lf_normalized_matches,
    untracked_monolithic_verified: verified, untracked_monolithic_not_present: 12 - verified
  });

  const archive = path.join(dir, "linux-like.tar");
  const checkout = path.join(dir, "linux-like");
  fs.mkdirSync(checkout);
  capture(run("git", ["-c", "core.autocrlf=false", "archive", "--format=tar", "--output=" + archive, "HEAD"], REPO), 0,
    "export LF source archive");
  capture(run("tar", ["-xf", archive, "-C", checkout], dir), 0, "extract LF source archive");
  assert.equal(fs.existsSync(path.join(checkout, ".git")), false);
  const root = "--repo-root=" + checkout;
  const flags = [root, "--allow-detached-archive"];
  const detached = JSON.parse(node(CONSERVATION_SCRIPT, flags, 0));
  assert.equal(detached.verdict, "POSTMERGE_CONSERVATION_PASS");
  assert.equal(detached.ancestry, "DETACHED_ARCHIVE_HASHES_ONLY");
  assert.deepEqual([detached.tracked_immutable, detached.authorized_upgrades, detached.untracked_monolithic_verified,
    detached.untracked_monolithic_not_present], [420, 15, 0, 12]);
  const paths = ["lean/AuditQICNLeanV2.lean", "lean/QICNLeanV2.lean", "lean/README.md",
    "scripts/verify-repo-hygiene.js"].map(p => "rigid-identity-framework/" + p);
  assert.deepEqual(Object.keys(pins.authorized_veta2_veta3_upgrades).sort(), paths.slice().sort());
  for (const report of [local, detached]) {
    assert.equal(report.schema, "qicn.phase1b.conservation-pins.v14");
    assert.equal(report.veta5_revision, pins.veta5_revision);
    assert.deepEqual(Object.keys(pins.authorized_veta6_upgrades).sort(), paths.slice().sort());
    assert.deepEqual(report.authorized_veta6_upgrades.map(row => row.path).sort(), paths.slice().sort());
    for (const { path: file, status, ...pin } of report.authorized_veta6_upgrades) {
      assert.deepEqual(pin, pins.authorized_veta6_upgrades[file]);
      const previous = pins.authorized_veta5_upgrades[file];
      assert.equal(pin.previous_git_sha256, previous.approved_git_sha256);
      assert.equal(pin.previous_disk_sha256, previous.approved_disk_sha256);
      assert.equal(pin.approved_disk_sha256, pin.approved_git_sha256);
      assert.notEqual(pin.approved_git_sha256, pin.previous_git_sha256);
      assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
    }
    assert.equal(report.veta4_revision, pins.veta4_revision);
    assert.deepEqual(Object.keys(pins.authorized_veta5_upgrades).sort(), paths.slice().sort());
    assert.deepEqual(report.authorized_veta5_upgrades.map(row => row.path).sort(), paths.slice().sort());
    for (const { path: file, status, ...pin } of report.authorized_veta5_upgrades) {
      assert.deepEqual(pin, pins.authorized_veta5_upgrades[file]);
      const previous = pins.authorized_veta4_upgrades[file];
      assert.equal(pin.previous_git_sha256, previous.approved_git_sha256);
      assert.equal(pin.previous_disk_sha256, previous.approved_disk_sha256);
      assert.equal(pin.approved_disk_sha256, pin.approved_git_sha256);
      assert.notEqual(pin.approved_git_sha256, pin.previous_git_sha256);
      assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
    }
    assert.equal(report.veta1_revision, pins.veta1_revision);
    assert.deepEqual(Object.keys(pins.authorized_veta4_upgrades).sort(), paths.slice().sort());
    assert.deepEqual(report.authorized_veta4_upgrades.map(row => row.path).sort(), paths.slice().sort());
    for (const { path: file, status, ...pin } of report.authorized_veta4_upgrades) {
      assert.deepEqual(pin, pins.authorized_veta4_upgrades[file]);
      const previous = pins.authorized_veta1_upgrades[file];
      assert.equal(pin.previous_git_sha256, previous.approved_git_sha256);
      assert.equal(pin.previous_disk_sha256, previous.approved_disk_sha256);
      assert.equal(pin.approved_disk_sha256, pin.approved_git_sha256);
      assert.notEqual(pin.approved_git_sha256, pin.previous_git_sha256);
      assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
    }
    assert.equal(report.veta2_veta3_revision, pins.veta2_veta3_revision);
    assert.deepEqual(Object.keys(pins.authorized_veta1_upgrades).sort(), paths.slice().sort());
    assert.deepEqual(report.authorized_veta1_upgrades.map(row => row.path).sort(), paths.slice().sort());
    for (const { path: file, status, ...pin } of report.authorized_veta1_upgrades) {
      assert.deepEqual(pin, pins.authorized_veta1_upgrades[file]);
      const previous = pins.authorized_veta2_veta3_upgrades[file];
      assert.equal(pin.previous_git_sha256, previous.approved_git_sha256);
      assert.equal(pin.previous_disk_sha256, previous.approved_disk_sha256);
      assert.notEqual(pin.approved_git_sha256, pin.previous_git_sha256);
      assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
    }
    assert.deepEqual(report.authorized_veta2_veta3_upgrades.map(row => row.path).sort(), paths.slice().sort());
    for (const { path: file, status, ...pin } of report.authorized_veta2_veta3_upgrades) {
      assert.deepEqual(pin, pins.authorized_veta2_veta3_upgrades[file]);
      const previous = pins.authorized_p2_p3_p4_upgrades[file] ?? pins.lote_ab_instrumentation[file];
      assert.equal(pin.previous_git_sha256, previous.approved_git_sha256);
      assert.equal(pin.previous_disk_sha256, previous.approved_disk_sha256);
      assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
    }
  }
  assert.equal(detached.authorized_p0ab_upgrades.length, 3);
  for (const { path: file, status, ...pin } of detached.authorized_p0ab_upgrades) {
    assert.equal(status, "EXACT_DISK_MATCH");
    assert.deepEqual(pin, pins.authorized_p0ab_upgrades[file]);
  }
  assert.equal(detached.authorized_p0cd_upgrades.length, 3);
  for (const { path: file, status, ...pin } of detached.authorized_p0cd_upgrades) {
    assert.equal(status, "EXACT_DISK_MATCH");
    assert.deepEqual(pin, pins.authorized_p0cd_upgrades[file]);
  }
  assert.equal(detached.authorized_p1_paper1_basecore_upgrades.length, 3);
  for (const { path: file, status, ...pin } of detached.authorized_p1_paper1_basecore_upgrades) {
    assert.equal(status, "EXACT_DISK_MATCH");
    assert.deepEqual(pin, pins.authorized_p1_paper1_basecore_upgrades[file]);
  }
  assert.equal(detached.authorized_lote_ab_upgrades.length, 3);
  for (const { path: file, status, ...pin } of detached.authorized_lote_ab_upgrades) {
    assert.equal(status, "EXACT_DISK_MATCH");
    assert.deepEqual(pin, pins.authorized_lote_ab_upgrades[file]);
  }
  assert.equal(detached.authorized_p2_p3_p4_upgrades.length, 3);
  for (const { path: file, status, ...pin } of detached.authorized_p2_p3_p4_upgrades) {
    assert.deepEqual(pin, pins.authorized_p2_p3_p4_upgrades[file]);
    const previous = pins.authorized_paper4_paper10_upgrades[file];
    assert.equal(pin.previous_git_sha256, previous.approved_git_sha256);
    assert.equal(pin.previous_disk_sha256, previous.approved_disk_sha256);
    assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
  }
  assert.equal(detached.authorized_paper4_paper10_upgrades.length, 4);
  for (const { path: file, status, ...pin } of detached.authorized_paper4_paper10_upgrades) {
    assert.equal(status, "EXACT_DISK_MATCH");
    assert.deepEqual(pin, pins.authorized_paper4_paper10_upgrades[file]);
  }
  assert.equal(detached.authorized_phaseM_lote1_upgrades.length, 3);
  assert.ok(detached.authorized_phaseM_lote1_upgrades.every(row => row.status === "EXACT_DISK_MATCH"));
  assert.equal(detached.authorized_phase2_upgrades.length, 5);
  assert.ok(detached.authorized_phase2_upgrades.every(row => row.status === "EXACT_DISK_MATCH"));
  assert.ok(detached.generated_sections.every((entry) => entry.status === "GENERATED_ARTIFACT_NOT_TRACKED"));
  assert.equal(detached.exact_disk_matches + detached.lf_normalized_matches, 435);
  assert.ok(detached.lf_normalized_matches > 0);
  record("linux_like_conservation", 0, detached.verdict, {
    ancestry: detached.ancestry, exact_disk_matches: detached.exact_disk_matches,
    lf_normalized_matches: detached.lf_normalized_matches, generated_verdict: "GENERATED_ARTIFACT_NOT_TRACKED",
    untracked_monolithic_not_present: 12
  });

  const unauthorized = JSON.parse(node(CONSERVATION_SCRIPT, [root], 1));
  assert.ok(unauthorized.failures.some((item) => item.reason === "GIT_ANCESTRY_REQUIRED"));
  record("archive_requires_explicit_opt_in", 1, unauthorized.verdict);

  for (const [name, file, offset = 0] of [
    ...paths.map((file, i) => ["veta6_byte_change_" + i, file, 9]),
    ...paths.map((file, i) => ["veta5_byte_change_" + i, file, 8]),
    ...paths.map((file, i) => ["veta4_byte_change_" + i, file, 7]),
    ...paths.map((file, i) => ["veta1_byte_change_" + i, file, 6]),
    ...paths.map((file, i) => ["veta2_veta3_byte_change_" + i, file, 5]),
    ["immutable_byte_change", "rigid-identity-framework/scripts/external-session-zero-adjudicator-v31.js"],
    ["approved_upgrade_byte_change", "rigid-identity-framework/scripts/verify-human-veto-signature-v28.js"],
    ["phase2_upgrade_byte_change", "rigid-identity-framework/registry/theorems.jsonl"],
    ["p0ab_umbrella_byte_change", "rigid-identity-framework/lean/QICNLean.lean"],
    ["p0ab_readme_byte_change", "rigid-identity-framework/lean/README.md"],
    ["p0cd_umbrella_byte_change", "rigid-identity-framework/lean/QICNLean.lean", 1],
    ["p0cd_readme_byte_change", "rigid-identity-framework/lean/README.md", 1],
    ["p0cd_hygiene_byte_change", "rigid-identity-framework/scripts/verify-repo-hygiene.js", 1],
    ["p1_umbrella_byte_change", "rigid-identity-framework/lean/QICNLean.lean", 2],
    ["p1_readme_byte_change", "rigid-identity-framework/lean/README.md", 2],
    ["p1_hygiene_byte_change", "rigid-identity-framework/scripts/verify-repo-hygiene.js", 2],
    ["paper4_paper10_umbrella_byte_change", "rigid-identity-framework/lean/QICNLean.lean", 3],
    ["paper4_paper10_readme_byte_change", "rigid-identity-framework/lean/README.md", 3],
    ["paper4_paper10_hygiene_byte_change", "rigid-identity-framework/scripts/verify-repo-hygiene.js", 3],
    ["paper4_paper10_rounding_byte_change", "rigid-identity-framework/scripts/lib/independent-block-inference.js"],
    ["chained_upgrade_byte_change", "rigid-identity-framework/scripts/verify-repo-hygiene.js"]
  ]) {
    const target = path.join(checkout, file);
    const original = fs.readFileSync(target);
    const mutation = Buffer.from(original);
    mutation[offset] ^= 1;
    fs.writeFileSync(target, mutation);
    try {
      const report = JSON.parse(node(CONSERVATION_SCRIPT, flags, 1));
      assert.equal(report.verdict, "POSTMERGE_CONSERVATION_FAIL");
      assert.ok(report.failures.some((entry) => entry.path === file && entry.reason === "CONTENT_MISMATCH"));
      record(name, 1, report.verdict, { reason: "CONTENT_MISMATCH" });
    } finally {
      fs.writeFileSync(target, original);
    }
  }

  const { file, lf } = withFrameworkSnapshot("phase1b-monolithic-probe", (snapshot) => {
    capture(run(process.execPath, ["scripts/build-monolithic-volume.js"], snapshot),
      0, "regenerate sections from archived sources");
    for (const file of generated) {
      const lf = lfText(fs.readFileSync(path.join(path.dirname(snapshot), file)));
      if (lf !== null && sha256(lf) === inventory[file]) return { file, lf };
    }
    assert.fail("A generated section must match the sealed LF digest");
  }, path.join(checkout, "rigid-identity-framework"));
  record("generated_section_anchored_in_isolated_build", 0, "GENERATED_ARTIFACT_LF_VERIFIED");
  const target = path.join(checkout, file);
  fs.mkdirSync(path.dirname(target), { recursive: true });
  const crlf = Buffer.from(lf.replace(/\n/g, "\r\n"));
  assert.notEqual(sha256(crlf), inventory[file]);
  fs.writeFileSync(target, crlf);
  const normalized = JSON.parse(node(CONSERVATION_SCRIPT, flags, 0));
  assert.ok(normalized.generated_sections.some((entry) => entry.path === file && entry.status === "GENERATED_ARTIFACT_LF_VERIFIED"));
  record("normalized_generated_section", 0, "GENERATED_ARTIFACT_LF_VERIFIED");

  crlf[0] ^= 1;
  fs.writeFileSync(target, crlf);
  const changed = JSON.parse(node(CONSERVATION_SCRIPT, flags, 1));
  assert.ok(changed.failures.some((entry) => entry.path === file && entry.reason === "GENERATED_ARTIFACT_HASH_MISMATCH"));
  record("altered_generated_section", 1, "GENERATED_ARTIFACT_HASH_MISMATCH");
}

function profilesAndRelease() {
  const [nodeProfile] = npm("verify:profile:node");
  assert.equal(nodeProfile.verdict, "PASS");
  assert.equal(nodeProfile.profiles.node.status, "PASS");
  assert.equal(nodeProfile.governance.status, "BLOCKED_POLICY");
  assert.equal(nodeProfile.governance.verdict, RAW_GOVERNANCE);
  record("node_profile", 0, nodeProfile.verdict, {
    governance_status: nodeProfile.governance.status, governance_verdict: nodeProfile.governance.verdict
  });

  const lean = JSON.parse(node(SCIENCE_SCRIPT, ["--profiles=lean"], 0));
  assert.deepEqual(lean.governance, { status: "NOT_EVALUATED", verdict: null, registered_human_reviewers: null, ...BOUNDARY });
  record("lean_profile_without_governance", 0, lean.verdict, { governance_status: lean.governance.status });

  const [science] = npm("verify:science");
  assert.equal(science.verdict, "PASS");
  assert.equal(science.profiles.node.status, "PASS");
  assert.ok(["PASS", "NOT_RUN"].includes(science.profiles.python.status));
  assert.equal(science.profiles.lean.status, "NOT_RUN");
  assert.equal(science.policy.verdict, "BLOCKED_POLICY");
  assert.deepEqual(science.policy.policy_blocking_reasons, [RAW_V31, RAW_GOVERNANCE]);
  verifyBoundary(science);
  record("science_profiles", 0, science.verdict, {
    node: "PASS", python: science.profiles.python.status, lean: "NOT_RUN", policy: science.policy.verdict,
    raw_verdicts: science.policy.policy_blocking_reasons
  });

  const strict = JSON.parse(node(SCIENCE_SCRIPT, ["--strict-policy"], 2));
  assert.equal(strict.verdict, "BLOCKED_POLICY");
  assert.deepEqual(strict.policy.policy_blocking_reasons, [RAW_V31, RAW_GOVERNANCE]);
  record("science_strict_policy", 2, strict.verdict, { raw_verdicts: strict.policy.policy_blocking_reasons });

  const [nodeRelease, legacyRelease] = npm("verify:release");
  assert.equal(nodeRelease.verdict, "PASS");
  assert.equal(nodeRelease.profiles.node.status, "PASS");
  assert.equal(Object.hasOwn(nodeRelease.profiles, "python"), false);
  assert.equal(legacyRelease.verdict, "LEGACY_EXACT_TUPLE_REGRESSION_PASS");
  assert.equal(legacyRelease.v35_passed, "6/6");
  assert.equal(legacyRelease.v31_verdict, RAW_V31);
  verifyBoundary(legacyRelease);
  record("release_gate", 0, "PASS", { v35: legacyRelease.v35_verdict, v31: legacyRelease.v31_verdict });
}

function main() {
  if (process.argv.length !== 2) {
    console.error("Unknown option for test:phase1b.");
    return 1;
  }
  const before = state();
  withTemporaryDirectory("qicn-phase1b-tests-", (dir) => {
    evaluateFixture(dir);
    conservation(dir);
    for (const file of [POLICY_SCRIPT, CONSERVATION_SCRIPT, SCIENCE_SCRIPT, "test-phase1b-gates.cjs"]) {
      node(file, ["--invalid-flag"], 1);
      record(file + "/unknown_flag", 1, "REJECTED");
    }
    profilesAndRelease();
  });
  assert.deepEqual(state(), before);
  console.log(JSON.stringify({ policy_boundary: POLICY_BOUNDARY, verdict: "PHASE_1B_GATES_PASS", checks: controls.length,
    live_tree_unchanged: true, legacy_jsons_unchanged: 5, frozen_legacy_sources_unchanged: 2, ...BOUNDARY }));
  return 0;
}

process.exitCode = main();
