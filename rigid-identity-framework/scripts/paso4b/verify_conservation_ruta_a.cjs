"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { execFileSync } = require("node:child_process");
const { command, requireGate, sha256 } = require("./common.cjs");

const root = path.resolve(__dirname, "../../..");
const campaigns = path.join(root, "rigid-identity-framework/docs/ai-platform-outputs/external-campaigns");
const manifest = name => path.join(campaigns, name, "SHA256_PRE.json");
const prior = manifest("CAMINO1C_CLOSED_LOOP_STOP_2026-11-30");
const current = manifest("RUTA_A_STOP_PASSIVITY_2026-11-30");
const git = (...args) => execFileSync("git", args, { cwd: root });

command(() => {
  const initial = JSON.parse(fs.readFileSync(current));
  requireGate(git("rev-parse", "main").toString().trim() === initial.base_commit
    && git("merge-base", "HEAD", "main").toString().trim() === initial.base_commit, "BLOCKED_PRESERVATION_REF");
  requireGate(sha256(fs.readFileSync(prior)) === initial.previous_inventory_sha256,
    "BLOCKED_PRESERVATION_SHA256");
  for (const [name, hash] of Object.entries(initial.files)) {
    requireGate(sha256(fs.readFileSync(path.join(root, name))) === hash,
      "BLOCKED_PRESERVATION_SHA256", name);
  }
  const baseline = JSON.parse(fs.readFileSync(prior));
  const exemptions = Object.keys(initial.authorized_instrumentation).sort();
  requireGate(JSON.stringify(exemptions) === JSON.stringify([
    "rigid-identity-framework/lean/AuditQICNLeanV2.lean",
    "rigid-identity-framework/lean/QICNLeanV2.lean",
    "rigid-identity-framework/scripts/v2/verify-v2.cjs"
  ]), "BLOCKED_PRESERVATION_SCOPE");
  requireGate(Object.entries(baseline.files).every(([file, hash]) =>
    (initial.files[file] ?? initial.authorized_instrumentation[file]) === hash), "BLOCKED_PRESERVATION_SHA256");
  for (const file of exemptions) {
    const blob = git("show", initial.base_commit + ":" + file);
    const hash = initial.authorized_instrumentation[file];
    const crlf = blob.toString("utf8").replace(/\r?\n/g, "\r\n");
    requireGate(sha256(blob) === hash || sha256(crlf) === hash, "BLOCKED_PRESERVATION_SHA256", file);
  }
  const changed = git("diff", "--name-only", initial.base_commit, "HEAD").toString().trim().split(/\r?\n/);
  const permitted = [
    ...exemptions,
    "rigid-identity-framework/package.json",
    "rigid-identity-framework/lean/QICNLeanV2/StopPassivity.lean",
    "rigid-identity-framework/docs/ai-platform-outputs/IMPLEMENTATION_TRACE_LEDGER.md",
    ...["passive_stop_models.py", "passive_stop_synthetic.py", "verify_ruta_a.py",
      "verify_ruta_a_controls.py", "verify_conservation_ruta_a.cjs"]
      .map(name => "rigid-identity-framework/scripts/paso4b/" + name),
  ];
  const dossierPrefix = "rigid-identity-framework/docs/ai-platform-outputs/external-campaigns/"
    + "RUTA_A_STOP_PASSIVITY_2026-11-30/";
  const outside = changed.filter(file => !permitted.includes(file) && !file.startsWith(dossierPrefix));
  requireGate(outside.length === 0, "BLOCKED_PRESERVATION_SCOPE", outside);
  return {
    verdict: "PRESERVATION_SHA256_EXACT", protected_paths: Object.keys(initial.files).length,
    prior_unchanged_paths: Object.keys(baseline.files).length - exemptions.length,
    prior_instrumentation_exemptions: exemptions,
    external_support_certified: false, external_holdout_used: false,
  };
});
