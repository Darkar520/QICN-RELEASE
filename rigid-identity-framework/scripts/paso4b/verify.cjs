"use strict";

const { command, requireGate } = require("./common.cjs");
const { run } = require("./verify_1b.cjs");

command(() => {
  const args = process.argv.slice(2);
  const full = args[0] === "--memory-rivals";
  const [flag, output, ...extra] = args.slice(full ? 1 : 0);
  requireGate(flag === "--output" && extra.length === 0, "BLOCKED_ISOLATED_OUTPUT_REQUIRED");
  return run(output, full);
});
