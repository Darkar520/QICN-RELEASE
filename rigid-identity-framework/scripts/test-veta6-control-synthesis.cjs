"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { FRAMEWORK, lfText } = require("./lib/phase1b-runtime.cjs");
const { validateVeta6Experiment } = require("./ci-public-receipts.cjs");
const { researchGate } = require("./lib/research-gate.cjs");

const boundary = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false";
const pinned = {
  "lean/QICNLeanV2/RegionalIncrementalStop.lean": "964e0dd1c2f7b512d11a007ac137b73d1990ae993a3c94869c216ec4acbf5518",
  "lean/QICNLeanV2/RobustForceSynthesis.lean": "7bf193b6e46726f355df1f0b999b2e35bf852df70967ef552ec246634ebbf1bf",
  "scripts/paso4b/run_veta6_control_synthesis.py": "b5dc47cdc45bfb6152ce40d34d2663ae5c808d7ca35288b35f1fa8752aea02d9",
  "scripts/paso4b/test_veta6_control_synthesis.py": "a2ca66ae313f51c7baa801251133fb0c10c7fa23476cd1b83c54cd6ceb41e7cb"
};

// Historical mixed line endings are valid. Only pinned files use strict LF/CRLF.
const historical = file => fs.readFileSync(path.join(FRAMEWORK, file)).toString("utf8").replace(/\r\n/gu, "\n");
researchGate({
  pinned, boundary, historical, strict: lfText, audited: 700,
  counts: { QICNLean: [113, 3096, 4466], QICNLeanV2: [25, 711, 878] },
  summary: process.env.QICN_VETA6_SUMMARY,
  test: "scripts/paso4b/test_veta6_control_synthesis.py",
  validate: validateVeta6Experiment, verdict: "VETA6_PASS"
});
