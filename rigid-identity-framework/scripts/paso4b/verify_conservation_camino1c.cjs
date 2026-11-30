"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { execFileSync } = require("node:child_process");
const { command, requireGate, sha256 } = require("./common.cjs");

const root = path.resolve(__dirname, "../../..");
const campaigns = path.join(root, "rigid-identity-framework/docs/ai-platform-outputs/external-campaigns");
const dossier = path.join(campaigns, "CAMINO1C_CLOSED_LOOP_STOP_2026-11-30");
const previous = path.join(campaigns, "CAMINO2_AND_HYSTERESIS_CAMPAIGN_2026-11-29/SHA256_PRE.json");
const digest = file => sha256(fs.readFileSync(file));
const git = (...args) => execFileSync("git", args, { cwd: root, encoding: "utf8" }).trim();

command(() => {
  requireGate(process.argv.length === 3, "BLOCKED_PRESERVATION_ARGUMENTS");
  const receipts = path.resolve(process.argv[2]);
  const manifest = JSON.parse(fs.readFileSync(path.join(dossier, "SHA256_PRE.json")));
  requireGate(git("rev-parse", "main") === manifest.base_commit
    && git("merge-base", "HEAD", "main") === manifest.base_commit, "BLOCKED_PRESERVATION_REF");
  requireGate(digest(previous) === manifest.previous_inventory_sha256, "BLOCKED_PRESERVATION_SHA256");
  for (const [file, hash] of Object.entries(manifest.files)) {
    requireGate(digest(path.join(root, file)) === hash, "BLOCKED_PRESERVATION_SHA256", file);
  }
  const old = JSON.parse(fs.readFileSync(previous));
  const oldHashes = Object.assign({}, ...Object.values(old.groups));
  requireGate(Object.keys(oldHashes).length === 420
    && Object.entries(oldHashes).every(([name, hash]) => manifest.files[name] === hash),
  "BLOCKED_PRESERVATION_SHA256");
  let checked = 0;
  let lf = 0;
  for (const [receipt, frozen] of Object.entries(manifest.historical)) {
    const file = path.join(receipts, receipt);
    requireGate(digest(file) === frozen.freeze_sha256, "BLOCKED_HISTORICAL_FREEZE_SHA256", receipt);
    const { programs } = JSON.parse(fs.readFileSync(file));
    requireGate(Object.keys(programs).length === Object.keys(frozen.programs).length, "BLOCKED_HISTORICAL_PROGRAMS");
    for (const [name, hash] of Object.entries(programs)) {
      const bytes = fs.readFileSync(path.join(__dirname, name));
      requireGate(hash === frozen.programs[name], "BLOCKED_HISTORICAL_PROGRAMS", name);
      if (sha256(bytes) !== hash) {
        requireGate(sha256(bytes.toString("utf8").replace(/\r\n/g, "\n")) === hash,
          "BLOCKED_HISTORICAL_PROGRAMS", name);
        lf++;
      }
      checked++;
    }
  }
  requireGate(checked === 32, "BLOCKED_HISTORICAL_PROGRAMS");
  return { verdict: "PRESERVATION_SHA256_EXACT", protected_paths: Object.keys(manifest.files).length,
    previous_protected_paths: 420, historical_programs: checked, historical_lf_representation: lf,
    external_support_certified: false, external_holdout_used: false };
});
