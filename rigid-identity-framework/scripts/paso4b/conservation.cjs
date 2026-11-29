"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { execFileSync } = require("node:child_process");
const { digestRecord, evaluatorFingerprint } = require("../lib/campaign-provenance");
const { command, requireGate, sha256, loadJson } = require("./common.cjs");

const repo = path.resolve(__dirname, "../../..");
const dossier = path.join(__dirname, "../../docs/ai-platform-outputs/external-campaigns",
  "PASO_4B_1B_STRONG_MEMORY_RIVAL_2026-11-27");
const caminoA = path.join(path.dirname(dossier), "CAMINO_A_TRAINED_CLOSED_LOOP_RIVALS_2026-11-28");
const opcion1 = path.join(path.dirname(dossier), "OPCION_1_STOP_VS_RETENTION_PROTOCOL_2026-11-28");
const git = (...args) => execFileSync("git", args, { cwd: repo, encoding: "utf8" }).trim();

function verifyConservation(snapshot = dossier) {
  const baseline = loadJson(snapshot, "SHA256_PRE");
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
  const prefix = "rigid-identity-framework/scripts/";
  const lf = digestRecord(Object.fromEntries(Object.keys(baseline.groups.evaluator_files).map(file =>
    [file.slice(prefix.length), sha256(fs.readFileSync(path.join(repo, file), "utf8").replace(/\r\n/g, "\n"))])));
  requireGate(lf === baseline.evaluator_lf_sha256, "BLOCKED_EVALUATOR_FINGERPRINT");
  const refs = { main: git("rev-parse", "main"), step_4a: git("rev-parse", "exp/paso-4a-external-benchmarks") };
  requireGate(refs.main === baseline.base_commit && refs.step_4a === baseline.step_4a_commit,
    "BLOCKED_PRESERVATION_REF", refs);
  requireGate(git("merge-base", "HEAD", refs.main) === refs.main, "BLOCKED_PRESERVATION_BASE");
  for (const [file, expected] of Object.entries(baseline.retrospective_manifest_sha256)) {
    const raw = execFileSync("git", ["show", refs.step_4a + ":" + file], { cwd: repo });
    requireGate(sha256(raw) === expected, "BLOCKED_4A_MANIFEST_SHA256", file);
  }
  return {
    verdict: "PRESERVATION_SHA256_EXACT", groups: counts, unique_paths: seen.size,
    evaluator_fingerprint_sha256: evaluator, evaluator_lf_sha256: lf,
    retrospective_manifests: Object.keys(baseline.retrospective_manifest_sha256).length,
    refs, external_support_certified: false, external_holdout_used: false
  };
}

if (require.main === module) command(() => {
  const args = process.argv.slice(2);
  const byFlag = { "--camino-a": caminoA, "--opcion1": opcion1 };
  requireGate(args.length === 0 || (args.length === 1 && Object.hasOwn(byFlag, args[0])),
    "BLOCKED_PRESERVATION_ARGUMENTS");
  return verifyConservation(byFlag[args[0]] ?? dossier);
});

module.exports = { verifyConservation };
