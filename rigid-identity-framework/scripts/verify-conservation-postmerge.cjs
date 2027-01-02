#!/usr/bin/env node
"use strict";

// BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false

const fs = require("node:fs");
const path = require("node:path");
const { execFileSync } = require("node:child_process");
const pins = require("./lib/phase1b-conservation-pins.json");
const { REPO, BOUNDARY, sha256, normalizedMatch, run, parseFlags } = require("./lib/phase1b-runtime.cjs");

const INVENTORY = "rigid-identity-framework/docs/ai-platform-outputs/external-campaigns/RUTA_A_STOP_PASSIVITY_2026-11-30/SHA256_PRE.json";
const GENERATED = /^rigid-identity-framework\/monolithic\/build\/sections\/(?:0[1-9]|1[0-2])-[^/]+\.tex$/u;
const HISTORICAL_BINARY = /\.(?:pdf|zip)$/iu;
const DIGEST = /^[a-f0-9]{64}$/u;
const PHASE2 = pins.authorized_phase2_upgrades;
const PHASE_M = pins.authorized_phaseM_lote1_upgrades;
const PHASE_P0AB = pins.authorized_p0ab_upgrades;
const PHASE_P0CD = pins.authorized_p0cd_upgrades;
const PHASE_P1_P1B = pins.authorized_p1_paper1_basecore_upgrades;
const LOTE_AB = pins.authorized_lote_ab_upgrades;
const PAPER4_PAPER10 = pins.authorized_paper4_paper10_upgrades;
const P234 = pins.authorized_p2_p3_p4_upgrades;
const VETA6 = pins.authorized_veta6_upgrades;
const VETA5 = pins.authorized_veta5_upgrades;
const VETA4 = pins.authorized_veta4_upgrades;
const VETA1 = pins.authorized_veta1_upgrades;
const VETAS = pins.authorized_veta2_veta3_upgrades;
// SHA256_PRE places these in authorized_instrumentation, outside its 445 files.
// Bind the original CRLF digests, the approved Lote AB checkpoint and the new blobs.
const V2_INDICES = ["rigid-identity-framework/lean/QICNLeanV2.lean",
  "rigid-identity-framework/lean/AuditQICNLeanV2.lean"];
const INSTRUMENTATION = pins.lote_ab_instrumentation;
const UPGRADE_PINS = { ...pins.authorized_phase1_upgrades, ...PHASE2, ...PHASE_M, ...PHASE_P0AB, ...PHASE_P0CD, ...PHASE_P1_P1B, ...LOTE_AB, ...PAPER4_PAPER10, ...P234, ...VETAS, ...VETA1, ...VETA4, ...VETA5, ...VETA6 };
const PHASE_M_FILES = [
  "rigid-identity-framework/lean/QICNLean.lean",
  "rigid-identity-framework/lean/README.md",
  "rigid-identity-framework/scripts/verify-repo-hygiene.js"
];
const PAPER4_PAPER10_FILES = [...PHASE_M_FILES,
  "rigid-identity-framework/scripts/lib/independent-block-inference.js"];
const PHASE2_FILES = [
  "rigid-identity-framework/basecore/core/sections/01_foundation_from_core.tex",
  "rigid-identity-framework/basecore/core/sections/03_identity_rigidity_absorbed.tex",
  "rigid-identity-framework/basecore/core/sections/07_operational_criterion_absorbed.tex",
  "rigid-identity-framework/registry/theorems.jsonl",
  "rigid-identity-framework/scripts/verify-repo-hygiene.js"
];

function regularBytes(root, relative) {
  const file = path.join(root, relative);
  if (!fs.lstatSync(file).isFile()) throw new Error("Not a regular file.");
  return fs.readFileSync(file);
}

function verifyGit(root, expectedTracked, generated, allowDetachedArchive, failures) {
  if (!fs.existsSync(path.join(root, ".git"))) {
    if (allowDetachedArchive) return "DETACHED_ARCHIVE_HASHES_ONLY";
    failures.push({ reason: "GIT_ANCESTRY_REQUIRED" });
    return "UNVERIFIED";
  }

  for (const sha of [pins.historical_merge_base, pins.ruta_a_revision, pins.phase1_revision, pins.phase2a_revision, pins.phaseM_revision, pins.p0ab_revision, pins.p0cd_revision, pins.p1_paper1_basecore_revision, pins.lote_ab_revision, pins.paper4_paper10_revision, pins.p2_p3_p4_revision, pins.veta2_veta3_revision, pins.veta1_revision, pins.veta4_revision, pins.veta5_revision]) {
    const ancestor = run("git", ["merge-base", "--is-ancestor", sha, "HEAD"], root);
    if (ancestor.status !== 0) failures.push({ reason: "REQUIRED_ANCESTOR_MISSING", commit: sha });
  }

  const tracked = run("git", ["ls-tree", "-r", "-z", "--name-only", "HEAD"], root);
  if (tracked.status !== 0) {
    failures.push({ reason: "GIT_TRACKED_PATHS_UNAVAILABLE" });
  } else {
    const catalog = new Set(tracked.stdout.split("\0"));
    for (const file of expectedTracked) {
      if (!catalog.has(file)) failures.push({ path: file, reason: "PROTECTED_FILE_NOT_VERSIONED" });
    }
    for (const file of generated) {
      if (catalog.has(file)) failures.push({ path: file, reason: "GENERATED_FILE_UNEXPECTEDLY_VERSIONED" });
    }
  }

  function checkBlob(file, revision, expected, kind) {
    try {
      const blob = execFileSync("git", ["cat-file", "blob", revision + ":" + file], {
        cwd: root, windowsHide: true, stdio: ["ignore", "pipe", "pipe"], maxBuffer: 16 * 1024 * 1024
      });
      if (sha256(blob) !== expected) {
        failures.push({ path: file, revision, reason: kind + "_MISMATCH" });
      }
    } catch {
      failures.push({ path: file, revision, reason: kind + "_UNAVAILABLE" });
    }
  }
  for (const [file, pin] of Object.entries(UPGRADE_PINS)) {
    const first = PHASE2[file] ?? PHASE_M[file] ?? INSTRUMENTATION[file] ?? pin;
    if (INSTRUMENTATION[file]) {
      checkBlob(file, pins.historical_merge_base, first.previous_git_sha256, "INSTRUMENTATION_BASELINE");
      checkBlob(file, pins.lote_ab_revision, first.approved_git_sha256, "INSTRUMENTATION_APPROVED");
    } else {
      checkBlob(file, pins.ruta_a_revision, first.previous_git_sha256, "AUTHORIZED_BASELINE_BLOB");
    }
    if (Object.hasOwn(PHASE2, file)) {
      checkBlob(file, pins.phase1_revision, first.previous_git_sha256, "AUTHORIZED_BASELINE_BLOB");
      checkBlob(file, pins.phase2a_revision, first.approved_git_sha256, "AUTHORIZED_APPROVED_BLOB");
    }
    if (Object.hasOwn(PHASE_M, file)) {
      checkBlob(file, pins.phase2a_revision, PHASE_M[file].previous_git_sha256, "AUTHORIZED_BASELINE_BLOB");
      checkBlob(file, pins.phaseM_revision, PHASE_M[file].approved_git_sha256, "AUTHORIZED_APPROVED_BLOB");
    }
    if (Object.hasOwn(PHASE_P0AB, file)) {
      checkBlob(file, pins.phaseM_revision, PHASE_P0AB[file].previous_git_sha256, "AUTHORIZED_BASELINE_BLOB");
      checkBlob(file, pins.p0ab_revision, PHASE_P0AB[file].approved_git_sha256, "AUTHORIZED_APPROVED_BLOB");
    }
    if (Object.hasOwn(PHASE_P0CD, file)) {
      checkBlob(file, pins.p0ab_revision, PHASE_P0CD[file].previous_git_sha256, "AUTHORIZED_BASELINE_BLOB");
      checkBlob(file, pins.p0cd_revision, PHASE_P0CD[file].approved_git_sha256, "AUTHORIZED_APPROVED_BLOB");
    }
    if (Object.hasOwn(PHASE_P1_P1B, file)) {
      checkBlob(file, pins.p0cd_revision, PHASE_P1_P1B[file].previous_git_sha256, "AUTHORIZED_BASELINE_BLOB");
      checkBlob(file, pins.p1_paper1_basecore_revision, PHASE_P1_P1B[file].approved_git_sha256, "AUTHORIZED_APPROVED_BLOB");
    }
    if (Object.hasOwn(LOTE_AB, file)) {
      checkBlob(file, pins.p1_paper1_basecore_revision, LOTE_AB[file].previous_git_sha256, "AUTHORIZED_BASELINE_BLOB");
      checkBlob(file, pins.lote_ab_revision, LOTE_AB[file].approved_git_sha256, "AUTHORIZED_APPROVED_BLOB");
    }
    if (Object.hasOwn(PAPER4_PAPER10, file)) {
      checkBlob(file, pins.lote_ab_revision, PAPER4_PAPER10[file].previous_git_sha256, "AUTHORIZED_BASELINE_BLOB");
    }
    if (Object.hasOwn(P234, file)) {
      checkBlob(file, pins.paper4_paper10_revision, PAPER4_PAPER10[file].approved_git_sha256, "AUTHORIZED_APPROVED_BLOB");
      checkBlob(file, pins.paper4_paper10_revision, P234[file].previous_git_sha256, "AUTHORIZED_BASELINE_BLOB");
    }
    if (P234[file]) {
      checkBlob(file, pins.p2_p3_p4_revision, P234[file].approved_git_sha256, "P234_APPROVED_BLOB");
    }
    if (VETAS[file]) {
      const previous = INSTRUMENTATION[file] ? pins.lote_ab_revision : pins.p2_p3_p4_revision;
      checkBlob(file, previous, VETAS[file].previous_git_sha256, "VETAS_PREVIOUS_BLOB");
      if (INSTRUMENTATION[file]) {
        checkBlob(file, pins.p2_p3_p4_revision, VETAS[file].previous_git_sha256, "VETAS_UNCHANGED_BLOB");
      }
    }
    if (VETA1[file]) {
      checkBlob(file, pins.veta2_veta3_revision, VETAS[file].approved_git_sha256, "VETAS_APPROVED_BLOB");
      checkBlob(file, pins.veta2_veta3_revision, VETA1[file].previous_git_sha256, "VETA1_PREVIOUS_BLOB");
    }
    if (VETA6[file]) {
      checkBlob(file, pins.veta5_revision, VETA5[file].approved_git_sha256, "VETA5_APPROVED_BLOB");
      checkBlob(file, pins.veta5_revision, VETA6[file].previous_git_sha256, "VETA6_PREVIOUS_BLOB");
    }
    if (VETA5[file]) {
      checkBlob(file, pins.veta4_revision, VETA4[file].approved_git_sha256, "VETA4_APPROVED_BLOB");
      checkBlob(file, pins.veta4_revision, VETA5[file].previous_git_sha256, "VETA5_PREVIOUS_BLOB");
    }
    if (VETA4[file]) {
      checkBlob(file, pins.veta1_revision, VETA1[file].approved_git_sha256, "VETA1_APPROVED_BLOB");
      checkBlob(file, pins.veta1_revision, VETA4[file].previous_git_sha256, "VETA4_PREVIOUS_BLOB");
    }
    checkBlob(file, "HEAD", pin.approved_git_sha256, "AUTHORIZED_APPROVED_BLOB");
  }
  return failures.length ? "GIT_CHECK_FAILED" : "VERIFIED_ANCESTORS";
}

function evaluate(root, allowDetachedArchive) {
  const bytes = regularBytes(root, INVENTORY);
  if (sha256(bytes) !== pins.historical_inventory_disk_sha256 && !normalizedMatch(bytes, pins.historical_inventory_git_sha256)) {
    throw new Error("Historical inventory digest mismatch.");
  }
  const inventory = JSON.parse(bytes.toString("utf8"));
  if (inventory.base_commit !== pins.historical_merge_base || inventory.external_support_certified !== false
      || inventory.external_holdout_used !== false) throw new Error("Historical inventory authority mismatch.");

  const files = Object.keys(inventory.files).sort();
  const generated = files.filter((file) => GENERATED.test(file));
  const tracked = [...files.filter((file) => !GENERATED.test(file)), ...V2_INDICES];
  const baseline = { ...inventory.files };
  for (const file of V2_INDICES) baseline[file] = inventory.authorized_instrumentation[file];
  const upgrades = tracked.filter((file) => Object.hasOwn(UPGRADE_PINS, file));
  const immutable = tracked.filter((file) => !Object.hasOwn(UPGRADE_PINS, file));
  if (pins.schema !== "qicn.phase1b.conservation-pins.v14"
      || pins.veta5_revision !== "c59808f0b0c464135975cd0a99e1d625ebab8d44"
      || Object.keys(VETA6).length !== 4
      || !Object.keys(VETA5).every(file => Object.hasOwn(VETA6, file))
      || pins.veta4_revision !== "b4d0df6871848e02612a063b24177bf406e8699b"
      || Object.keys(VETA5).length !== 4
      || !Object.keys(VETA4).every(file => Object.hasOwn(VETA5, file))
      || pins.veta1_revision !== "0b493f4567dd195dc41ecbdab7c94173cf4fa8df"
      || Object.keys(VETA4).length !== 4
      || !Object.keys(VETA1).every(file => Object.hasOwn(VETA4, file))
      || pins.veta2_veta3_revision !== "026574caa479f7593b3b6743b3610d605bcf26c3"
      || Object.keys(VETA1).length !== 4
      || !Object.keys(VETAS).every(file => Object.hasOwn(VETA1, file))
      || pins.p2_p3_p4_revision !== "9fa12ba8a074f37ad3086649b7d46adec4b2c475"
      || Object.keys(INSTRUMENTATION).length !== 2
      || !V2_INDICES.every(file => !files.includes(file) && DIGEST.test(baseline[file])
          && Object.hasOwn(INSTRUMENTATION, file) && DIGEST.test(INSTRUMENTATION[file].previous_git_sha256))
      || Object.keys(VETAS).length !== 4
      || ![...V2_INDICES, ...PHASE_M_FILES.slice(1)].every(file => Object.hasOwn(VETAS, file))
      || pins.paper4_paper10_revision !== "256de5ad7aeab5f75c2934b13ed68e52d81972ad"
      || Object.keys(P234).length !== 3 || !PHASE_M_FILES.every(file => Object.hasOwn(P234, file))
      || pins.lote_ab_revision !== "a281c480c184c0e03512e1eecd29ab8f9ddec3ac"
      || Object.keys(PAPER4_PAPER10).length !== 4 || !PAPER4_PAPER10_FILES.every(file => Object.hasOwn(PAPER4_PAPER10, file))
      || pins.p1_paper1_basecore_revision !== "2552a8cab82ed63f2c6330b440082add591f85bd"
      || Object.keys(LOTE_AB).length !== 3 || !PHASE_M_FILES.every(file => Object.hasOwn(LOTE_AB, file))
      || pins.p0cd_revision !== "2769f0f07b7279425512421032f417e0b26dcbf2"
      || pins.p0ab_revision !== "0a13d17daca27bcc69b551c94de80d35526bf5d5"
      || pins.phaseM_revision !== "2f56ac7adcfb9f2a51c43e1393ea3510e71d1ef6"
      || pins.phase2a_revision !== "8a85b5fd57b265350ab72d9481b11214282b147c"
      || pins.phase1_revision !== "7e0e104232fc4406837cee32f64df6e7e5e060db"
      || Object.keys(pins.authorized_phase1_upgrades).length !== 5
      || Object.keys(PHASE2).length !== 5 || !PHASE2_FILES.every(file => Object.hasOwn(PHASE2, file))
      || Object.keys(PHASE_M).length !== 3 || !PHASE_M_FILES.every(file => Object.hasOwn(PHASE_M, file))
      || Object.keys(PHASE_P0AB).length !== 3 || !PHASE_M_FILES.every(file => Object.hasOwn(PHASE_P0AB, file))
      || Object.keys(PHASE_P0CD).length !== 3 || !PHASE_M_FILES.every(file => Object.hasOwn(PHASE_P0CD, file))
      || Object.keys(PHASE_P1_P1B).length !== 3 || !PHASE_M_FILES.every(file => Object.hasOwn(PHASE_P1_P1B, file))
      || files.length !== 445 || generated.length !== 12 || upgrades.length !== 15 || immutable.length !== 420
      || Object.keys(UPGRADE_PINS).length !== 15
      || !files.every((file) => !path.isAbsolute(file) && !file.includes("\\") && !file.split("/").includes("..")
        && DIGEST.test(inventory.files[file]))) {
    throw new Error("Historical inventory layout mismatch.");
  }

  const failures = [];
  const ancestry = verifyGit(root, tracked, generated, allowDetachedArchive, failures);
  const counts = {
    tracked_immutable: immutable.length, authorized_upgrades: upgrades.length,
    exact_disk_matches: 0, lf_normalized_matches: 0,
    untracked_monolithic_verified: 0, untracked_monolithic_not_present: 0
  };
  const authorized_phase1_upgrades = [];
  const authorized_phase2_upgrades = [];
  const authorized_phaseM_lote1_upgrades = [];
  const authorized_p0ab_upgrades = [];
  const authorized_p0cd_upgrades = [];
  const authorized_veta6_upgrades = [];
  const authorized_veta5_upgrades = [];
  const authorized_veta4_upgrades = [];
  const authorized_veta1_upgrades = [];
  const authorized_veta2_veta3_upgrades = [];
  const authorized_p2_p3_p4_upgrades = [];
  const authorized_paper4_paper10_upgrades = [];
  const authorized_lote_ab_upgrades = [];
  const authorized_p1_paper1_basecore_upgrades = [];
  const generated_sections = [];
  for (const file of tracked) {
    const pin = UPGRADE_PINS[file];
    const first = PHASE2[file] ?? PHASE_M[file] ?? INSTRUMENTATION[file] ?? pin;
    if (first && first.previous_disk_sha256 !== baseline[file]) {
      failures.push({ path: file, reason: "AUTHORIZED_BASELINE_INVENTORY_MISMATCH" });
    }
    let disk = baseline[file];
    let git = INSTRUMENTATION[file]?.previous_git_sha256 ?? pins.historical_lf_variants[file] ?? disk;
    for (const [stage, entry] of [["PHASE2", PHASE2[file]], ["PHASE_M", PHASE_M[file]],
      ["PHASE_P0AB", PHASE_P0AB[file]], ["PHASE_P0CD", PHASE_P0CD[file]],
      ["PHASE_P1_P1B", PHASE_P1_P1B[file]], ["LOTE_AB", LOTE_AB[file]],
      ["PAPER4_PAPER10", PAPER4_PAPER10[file]], ["P234", P234[file]],
      ["LOTE_AB_INSTRUMENTATION", INSTRUMENTATION[file]], ["VETA2_VETA3", VETAS[file]],
      ["VETA1", VETA1[file]], ["VETA4", VETA4[file]], ["VETA5", VETA5[file]], ["VETA6", VETA6[file]]]) {
      if (!entry) continue;
      if (entry.previous_disk_sha256 !== disk || entry.previous_git_sha256 !== git
          || !DIGEST.test(entry.approved_git_sha256) || entry.approved_disk_sha256 !== entry.approved_git_sha256
          || entry.approved_git_sha256 === git) {
        failures.push({ path: file, reason: "INVALID_" + stage + "_PIN" });
      }
      disk = entry.approved_disk_sha256;
      git = entry.approved_git_sha256;
    }
    try {
      const content = regularBytes(root, file);
      const actual = sha256(content);
      const diskExpected = pin?.approved_disk_sha256 ?? inventory.files[file];
      const lfExpected = pin?.approved_git_sha256 ?? pins.historical_lf_variants[file] ?? diskExpected;
      let status = "CONTENT_MISMATCH";
      if (actual === diskExpected) {
        status = "EXACT_DISK_MATCH";
        counts.exact_disk_matches++;
      } else if (!HISTORICAL_BINARY.test(file) && (actual === lfExpected || normalizedMatch(content, lfExpected))) {
        status = "LF_NORMALIZED_MATCH";
        counts.lf_normalized_matches++;
      } else {
        failures.push({ path: file, reason: status, actual_sha256: actual, expected_disk_sha256: diskExpected, expected_lf_sha256: lfExpected });
      }
      // Each stage keeps its historical digests. Status describes the current checkout at the end of the chain.
      if (pins.authorized_phase1_upgrades[file]) authorized_phase1_upgrades.push({ path: file, status, ...pins.authorized_phase1_upgrades[file] });
      if (PHASE2[file]) authorized_phase2_upgrades.push({ path: file, status, ...PHASE2[file] });
      if (PHASE_M[file]) authorized_phaseM_lote1_upgrades.push({ path: file, status, ...PHASE_M[file] });
      if (PHASE_P0AB[file]) authorized_p0ab_upgrades.push({ path: file, status, ...PHASE_P0AB[file] });
      if (PHASE_P0CD[file]) authorized_p0cd_upgrades.push({ path: file, status, ...PHASE_P0CD[file] });
      if (VETA6[file]) authorized_veta6_upgrades.push({ path: file, status, ...VETA6[file] });
      if (VETA5[file]) authorized_veta5_upgrades.push({ path: file, status, ...VETA5[file] });
      if (VETA4[file]) authorized_veta4_upgrades.push({ path: file, status, ...VETA4[file] });
      if (VETA1[file]) authorized_veta1_upgrades.push({ path: file, status, ...VETA1[file] });
      if (VETAS[file]) authorized_veta2_veta3_upgrades.push({ path: file, status, ...VETAS[file] });
      if (P234[file]) authorized_p2_p3_p4_upgrades.push({ path: file, status, ...P234[file] });
      if (PAPER4_PAPER10[file]) authorized_paper4_paper10_upgrades.push({ path: file, status, ...PAPER4_PAPER10[file] });
      if (LOTE_AB[file]) authorized_lote_ab_upgrades.push({ path: file, status, ...LOTE_AB[file] });
      if (PHASE_P1_P1B[file]) authorized_p1_paper1_basecore_upgrades.push({ path: file, status, ...PHASE_P1_P1B[file] });
    } catch (error) {
      failures.push({ path: file, reason: error.code === "ENOENT" ? "PROTECTED_FILE_MISSING" : "PROTECTED_FILE_UNREADABLE" });
    }
  }

  for (const file of generated) {
    let status;
    try {
      const content = regularBytes(root, file);
      if (sha256(content) === inventory.files[file]) {
        status = "GENERATED_ARTIFACT_VERIFIED";
        counts.untracked_monolithic_verified++;
      } else if (normalizedMatch(content, inventory.files[file])) {
        status = "GENERATED_ARTIFACT_LF_VERIFIED";
        counts.untracked_monolithic_verified++;
      } else {
        status = "GENERATED_ARTIFACT_HASH_MISMATCH";
        failures.push({ path: file, reason: status });
      }
    } catch (error) {
      if (error.code === "ENOENT") {
        status = "GENERATED_ARTIFACT_NOT_TRACKED";
        counts.untracked_monolithic_not_present++;
      } else {
        status = "GENERATED_ARTIFACT_UNREADABLE";
        failures.push({ path: file, reason: status });
      }
    }
    generated_sections.push({ path: file, status });
  }
  return {
    verdict: failures.length ? "POSTMERGE_CONSERVATION_FAIL" : "POSTMERGE_CONSERVATION_PASS",
    schema: pins.schema, policy_boundary: pins.policy_boundary, authorized_veta2_veta3_upgrades,
    veta5_revision: pins.veta5_revision, authorized_veta6_upgrades,
    veta4_revision: pins.veta4_revision, authorized_veta5_upgrades,
    veta1_revision: pins.veta1_revision, authorized_veta4_upgrades,
    veta2_veta3_revision: pins.veta2_veta3_revision, authorized_veta1_upgrades,
    ancestry, ...counts, authorized_phase1_upgrades, authorized_phase2_upgrades, authorized_phaseM_lote1_upgrades,
    authorized_p0ab_upgrades, authorized_p0cd_upgrades, authorized_p1_paper1_basecore_upgrades, authorized_lote_ab_upgrades,
    authorized_paper4_paper10_upgrades, authorized_p2_p3_p4_upgrades, generated_sections, failures, ...BOUNDARY
  };
}

function main(argv) {
  let report;
  try {
    const options = parseFlags(argv, { "repo-root": "value", "allow-detached-archive": "switch" });
    report = evaluate(path.resolve(options["repo-root"] ?? REPO), options["allow-detached-archive"] === true);
  } catch (error) {
    report = { verdict: "POSTMERGE_CONSERVATION_FAIL", failures: [{ reason: error.code ?? error.message }], ...BOUNDARY };
  }
  console.log(JSON.stringify(report));
  return report.verdict === "POSTMERGE_CONSERVATION_PASS" ? 0 : 1;
}

if (require.main === module) process.exitCode = main(process.argv.slice(2));

module.exports = { INVENTORY, V2_INDICES, evaluate };
