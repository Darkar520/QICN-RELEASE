"use strict";

const crypto = require("node:crypto");
const fs = require("node:fs");
const { parseArgs } = require("node:util");
const { DRY_RUN, EXTERNAL_CANDIDATE } = require("../lib/campaign-provenance");
const { requireGate, saveJson, freshOutput, outsideRepository } = require("./common.cjs");
const { readChain, signStage, blindView, utc } = require("./custody.cjs");
const { FLAGS, ingestOpaque, scoreBlind } = require("./blind_bench.cjs");
const { INCONCLUSIVE, checkFreezeV2, writeFreezeV2, evaluateV2 } = require("./bench_v2.cjs");

function runCli(operation, args) {
  const { values } = parseArgs({ args, options: Object.fromEntries([
    "input", "bundle", "trust", "raw", "output", "acquisition-at", "phase",
    "key", "context", "issued-at"
  ].map(flag => [flag, { type: "string" }])) });
  const output = outsideRepository(values.output);
  const read = file => JSON.parse(fs.readFileSync(file, "utf8"));
  if (operation === "prepare_v2") {
    const input = read(values.input);
    requireGate([DRY_RUN, EXTERNAL_CANDIDATE].includes(input.context.origin), "BLOCKED_EVIDENCE_LABEL");
    const artifacts = writeFreezeV2(freshOutput(output), input, input.context);
    return { status: "READY_FOR_FREEZE_SIGNATURE", n_frozen: artifacts.calibration_4b_plan.n_frozen, ...FLAGS };
  }
  if (operation === "sign_phase") {
    const key = crypto.createPrivateKey(fs.readFileSync(values.key));
    const anchor = signStage(outsideRepository(fs.realpathSync(output)), values.phase,
      key, read(values.context), values["issued-at"]);
    return { status: "SIGNED_PHASE", phase: values.phase, sha256: anchor, ...FLAGS };
  }
  const trust = read(values.trust);
  if (operation === "make_blind_view") {
    const prefix = readChain(values.bundle, trust, "acquisition");
    checkFreezeV2(prefix);
    blindView(values.bundle, output);
    return { status: "BLIND_VIEW_READY", ...FLAGS };
  }
  if (operation === "score_blind") {
    const artifact = scoreBlind(values.bundle, trust);
    saveJson(freshOutput(output), "opaque_scores", artifact);
    return { status: "OPAQUE_SCORES_READY_FOR_SIGNATURE", rows: artifact.rows.length, ...FLAGS };
  }
  if (operation === "ingest_bench_run") {
    requireGate(utc(values["acquisition-at"]), "BLOCKED_INTRA_BLOCK_ORDER_OR_ARM_TIME");
    const bundle = readChain(values.bundle, trust, "freeze");
    checkFreezeV2(bundle);
    const acquired = ingestOpaque(fs.readFileSync(values.raw), bundle, Date.parse(values["acquisition-at"]));
    const target = freshOutput(output);
    for (const [name, artifact] of Object.entries(acquired)) saveJson(target, name, artifact);
    return { status: "OPAQUE_ACQUISITION_READY_FOR_SIGNATURE", n_frozen: acquired.independence_record.blocks.length, ...FLAGS };
  }
  requireGate(operation === "evaluate", "BLOCKED_UNKNOWN_COMMAND");
  const { receipt, inputs } = evaluateV2(values.bundle, trust, values.raw ? fs.readFileSync(values.raw) : undefined);
  const target = freshOutput(output);
  saveJson(target, "eb_contrasts_input", inputs);
  saveJson(target, "eb_extension_receipt", receipt);
  if (receipt.verdict === INCONCLUSIVE) process.exitCode = 2;
  return { verdict: receipt.verdict, memory_diagnostic: receipt.memory_diagnostic, n_frozen: receipt.n_frozen, ...FLAGS };
}

module.exports = { runCli };
