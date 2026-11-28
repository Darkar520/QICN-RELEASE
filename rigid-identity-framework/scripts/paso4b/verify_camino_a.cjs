"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { spawnSync } = require("node:child_process");
const { EXTERNAL_CANDIDATE } = require("../lib/campaign-provenance");
const { Blocked, command, fileDigest, freshOutput, requireGate, saveJson, sha256 } = require("./common.cjs");
const { FLAGS } = require("./blind_bench.cjs");
const { evaluateV2 } = require("./bench_v2.cjs");
const { makeCampaignV2 } = require("./simulator_v2.cjs");
const { verifyGatedBench } = require("./camino_a_bench.cjs");

const python = process.env.QICN_4B_PYTHON || (process.platform === "win32" ? "python" : "python3");
const CONTROLS = {
  nc_a1_budget_exceeded: "BLOCKED_MEMORY_RIVAL_BUDGET",
  nc_a2_holdout_leak_or_teacher_forcing: "BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING",
  nc_a3_unstable_rollout: "BLOCKED_MEMORY_RIVAL_STABILITY",
  nc_a4_undertrained_weak_rival: "BLOCKED_WEAK_MEMORY_RIVAL",
  nc_a5_trained_rival_matches_qicn_blocks_claim: "NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL"
};

function runPython(folder, label, args, code, verdict) {
  const runner = path.join(__dirname, "run_camino_a_trained_rivals_4a.py");
  const child = spawnSync(python, ["-B", runner, ...args, "--output", path.join(folder, label)], {
    encoding: "utf8", maxBuffer: 16 * 1024 * 1024, env: { ...process.env, OPENBLAS_NUM_THREADS: "1", PYTHONUTF8: "1" }
  });
  const body = Buffer.from((child.stdout ?? "") + (child.stderr ?? ""));
  fs.writeFileSync(path.join(folder, label + ".log"), body, { flag: "wx" });
  requireGate(!child.error && child.status === code, "BLOCKED_CAMINO_A_WRONG_EXIT",
    { label, expected: code, actual: child.status, stderr: child.stderr });
  const raw = JSON.parse(child.stdout);
  requireGate(raw.verdict === verdict && raw.external_support_certified === false && raw.external_holdout_used === false,
    "BLOCKED_CAMINO_A_WRONG_VERDICT", { label, expected: verdict, received: raw.verdict });
  return { id: label, exit_code: code, verdict, sha256: sha256(body), raw };
}

function externalAudit(directory) {
  fs.mkdirSync(directory);
  const campaign = makeCampaignV2(directory, {
    origin: EXTERNAL_CANDIDATE,
    mutateFreeze: input => { input.memory_rival_fit.fits.m1.budget.param_count += 1; }
  });
  let result;
  try {
    evaluateV2(campaign.directory, campaign.trust, campaign.rawBytes);
  } catch (error) {
    if (!(error instanceof Blocked)) throw error;
    result = { ...FLAGS, verdict: error.reason, memory_rival_audit: error.detail?.memory_rival_audit,
      signed_memory_contract_exercised: true };
  }
  requireGate(result?.verdict === "BLOCKED_EXTERNAL_HOLDOUT_ATTESTATION"
    && result.memory_rival_audit?.verdict === "BLOCKED_MEMORY_RIVAL_BUDGET",
  "BLOCKED_CAMINO_A_ATTESTATION_AUDIT", result);
  saveJson(directory, "result", result);
  return { ...result, sha256: fileDigest(directory, "result") };
}

function run(output) {
  const root = freshOutput(output);
  const fixture = runPython(root, "self-test", ["--self-test"], 0, "CAMINO_A_TYPED_FIXTURE_PASS");
  const controls = Object.entries(CONTROLS).map(([name, reason]) => runPython(root, name, ["--control", name], 2, reason));
  const gated = verifyGatedBench(path.join(root, "gated-bank"));
  const external = externalAudit(path.join(root, "unattested-invalid-rival"));
  const report = { verdict: "PASS", ...FLAGS, fixture, negative_total: controls.length,
    negative_rejections: controls.length, controls, gated, external };
  saveJson(root, "suite-summary", report);
  return report;
}

if (require.main === module) {
  command(() => {
    const [flag, output, ...rest] = process.argv.slice(2);
    requireGate(flag === "--output" && rest.length === 0, "BLOCKED_ISOLATED_OUTPUT_REQUIRED");
    return run(output);
  });
}
