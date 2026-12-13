#!/usr/bin/env node
"use strict";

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
const UPGRADE_PINS = { ...pins.authorized_phase1_upgrades, ...PHASE2 };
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

  for (const sha of [pins.historical_merge_base, pins.ruta_a_revision, pins.phase1_revision]) {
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
    checkBlob(file, pins.ruta_a_revision, pin.previous_git_sha256, "AUTHORIZED_BASELINE_BLOB");
    if (Object.hasOwn(PHASE2, file)) {
      checkBlob(file, pins.phase1_revision, pin.previous_git_sha256, "AUTHORIZED_BASELINE_BLOB");
      checkBlob(file, "HEAD", pin.approved_git_sha256, "AUTHORIZED_APPROVED_BLOB");
    }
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
  const tracked = files.filter((file) => !GENERATED.test(file));
  const upgrades = tracked.filter((file) => Object.hasOwn(UPGRADE_PINS, file));
  const immutable = tracked.filter((file) => !Object.hasOwn(UPGRADE_PINS, file));
  if (pins.schema !== "qicn.phase1b.conservation-pins.v2"
      || pins.phase1_revision !== "7e0e104232fc4406837cee32f64df6e7e5e060db"
      || Object.keys(pins.authorized_phase1_upgrades).length !== 5
      || Object.keys(PHASE2).length !== 5 || !PHASE2_FILES.every(file => Object.hasOwn(PHASE2, file))
      || files.length !== 445 || generated.length !== 12 || upgrades.length !== 10 || immutable.length !== 423
      || Object.keys(UPGRADE_PINS).length !== 10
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
  const generated_sections = [];
  for (const file of tracked) {
    const pin = UPGRADE_PINS[file];
    if (pin && pin.previous_disk_sha256 !== inventory.files[file]) {
      failures.push({ path: file, reason: "AUTHORIZED_BASELINE_INVENTORY_MISMATCH" });
    }
    const phase2 = Object.hasOwn(PHASE2, file);
    if (phase2 && (pin.previous_git_sha256 !== (pins.historical_lf_variants[file] ?? inventory.files[file])
        || !DIGEST.test(pin.approved_git_sha256) || pin.approved_disk_sha256 !== pin.approved_git_sha256
        || pin.approved_git_sha256 === pin.previous_git_sha256)) {
      failures.push({ path: file, reason: "INVALID_PHASE2_PIN" });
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
      if (pin) (phase2 ? authorized_phase2_upgrades : authorized_phase1_upgrades).push({ path: file, status, ...pin });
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
    ancestry, ...counts, authorized_phase1_upgrades, authorized_phase2_upgrades, generated_sections, failures, ...BOUNDARY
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

module.exports = { INVENTORY, evaluate };
