"use strict";

const path = require("node:path");
const { command } = require("./common.cjs");
const { verifyConservation } = require("./conservation.cjs");

const snapshot = path.join(
  __dirname,
  "../../docs/ai-platform-outputs/external-campaigns",
  "CAMINO2_AND_HYSTERESIS_CAMPAIGN_2026-11-29"
);

if (require.main === module) {
  command(() => verifyConservation(snapshot));
}
