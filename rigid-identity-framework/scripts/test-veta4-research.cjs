"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { FRAMEWORK, lfText } = require("./lib/phase1b-runtime.cjs");
const { validateVeta4Experiment } = require("./ci-public-receipts.cjs");
const { researchGate } = require("./lib/research-gate.cjs");

const boundary = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false";
const pinned = {
  "lean/QICNLeanV2/C1WipingOutTrichotomy.lean": "485980dc0af3c3a5a45475d4f82ad1bb0393af3ea76e0351de0591478a809160",
  "lean/QICNLeanV2/DestructiveReadoutAndAmortization.lean": "7e94bfeac89067732ffa1e8d01100c238610d2ae6a3edfbcf7b99d7960d80889",
  "scripts/paso4b/run_veta4_experiments.py": "e67d6b523b1a2da1c47b8a2bff7f287f76fa1d932b4902bc8479ff92aa68465c",
  "scripts/paso4b/test_veta4_research.py": "9447fd6dce337c2ae8af2ec28e7d70ff7fe8c19d5d5e5f0a4804ae911c98eb73"
};

// Historical mixed line endings are valid. Only pinned files use strict LF/CRLF.
const historical = file => fs.readFileSync(path.join(FRAMEWORK, file)).toString("utf8").replace(/\r\n/gu, "\n");
researchGate({
  pinned, boundary, historical, strict: lfText, audited: 700,
  counts: { QICNLean: [113, 3096, 4466], QICNLeanV2: [25, 711, 878] },
  summary: process.env.QICN_VETA4_SUMMARY,
  test: "scripts/paso4b/test_veta4_research.py",
  validate: validateVeta4Experiment, verdict: "VETA4_PASS"
});
