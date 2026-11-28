"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { execFileSync } = require("node:child_process");
const { evaluatorFingerprint } = require("../lib/campaign-provenance");
const { command, requireGate, sha256, loadJson } = require("./common.cjs");

const repo = path.resolve(__dirname, "../../..");
const dossier = path.join(__dirname, "../../docs/ai-platform-outputs/external-campaigns",
  "PASO_4B_CALIBRATION_AND_KIT_2026-11-27");
const git = (...args) => execFileSync("git", args, { cwd: repo, encoding: "utf8" }).trim();

function verifyConservation() {
  const baseline = loadJson(dossier, "SHA256_PRE_4B");
  const counts = {};
  const seen = new Map();
  for (const [group, files] of Object.entries(baseline.groups)) {
    counts[group] = Object.keys(files).length;
    for (const [file, digest] of Object.entries(files)) {
      if (!seen.has(file)) seen.set(file, sha256(fs.readFileSync(path.join(repo, file))));
      requireGate(seen.get(file) === digest, "BLOCKED_PRESERVATION_SHA256", { group, file });
    }
  }
  const evaluator = evaluatorFingerprint();
  requireGate(evaluator === baseline.evaluator_fingerprint_sha256, "BLOCKED_EVALUATOR_FINGERPRINT");
  const refs = { main: git("rev-parse", "main"), step_4a: git("rev-parse", "exp/paso-4a-external-benchmarks") };
  requireGate(refs.main === baseline.base_commit && refs.step_4a === baseline.step_4a_commit,
    "BLOCKED_PRESERVATION_REF", refs);
  requireGate(git("merge-base", "HEAD", refs.main) === refs.main, "BLOCKED_PRESERVATION_BASE");
  return {
    verdict: "PRESERVATION_SHA256_EXACT", groups: counts, unique_paths: seen.size,
    evaluator_fingerprint_sha256: evaluator, refs, external_support_certified: false
  };
}

if (require.main === module) command(verifyConservation);

module.exports = { verifyConservation };
