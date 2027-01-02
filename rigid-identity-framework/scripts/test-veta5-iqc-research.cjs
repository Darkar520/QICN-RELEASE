"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { FRAMEWORK, lfText } = require("./lib/phase1b-runtime.cjs");
const { validateVeta5Experiment } = require("./ci-public-receipts.cjs");
const { researchGate } = require("./lib/research-gate.cjs");

const boundary = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false";
const pinned = {
  "lean/QICNLeanV2/PlasticDissipationIQC.lean": "e8dda472b8286cf9e7b7d2e220983fe91a57c042190510ee7fcac13a32d2c882",
  "lean/QICNLeanV2/NonPassiveClosedLoopIQC.lean": "0037d590e4f3c95a0ae5f539e8ff413fe0f2fa2670cd8dea62ff8ffdf8338b84",
  "scripts/paso4b/run_veta5_iqc_experiments.py": "bc9e7949c6794f63070ec431805d10f9f90372934e700faae2de19c69c07bc04",
  "scripts/paso4b/test_veta5_iqc_research.py": "9dd312c8b1100891d76ce3a8407af1d6683ddb61b4d39f0bf8ad1bbbfe95786d"
};

// Historical mixed line endings are valid. Only pinned files use strict LF/CRLF.
const historical = file => fs.readFileSync(path.join(FRAMEWORK, file)).toString("utf8").replace(/\r\n/gu, "\n");
researchGate({
  pinned, boundary, historical, strict: lfText, audited: 700,
  counts: { QICNLean: [113, 3096, 4466], QICNLeanV2: [25, 711, 878] },
  summary: process.env.QICN_VETA5_SUMMARY,
  test: "scripts/paso4b/test_veta5_iqc_research.py",
  validate: validateVeta5Experiment, verdict: "VETA5_PASS"
});
