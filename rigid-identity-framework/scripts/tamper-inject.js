const crypto = require("node:crypto");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");

const TAMPER_TYPES = new Set([
  "malformed_json",
  "hash_mismatch",
  "hash_corruption",
  "protocol_violation_missing_field"
]);

function stableJson(value) {
  if (Array.isArray(value)) return `[${value.map(stableJson).join(",")}]`;
  if (value !== null && typeof value === "object") {
    const entries = Object.keys(value).sort().map((key) => `${JSON.stringify(key)}:${stableJson(value[key])}`);
    return `{${entries.join(",")}}`;
  }
  return JSON.stringify(value);
}

function payloadDigest(run) {
  const { prediction_id, seed, protocol_version, payload } = run.run_summary;
  const semantic = { prediction_id, seed, protocol_version, payload, verdict: run.run_verdict };
  return crypto.createHash("sha256").update(stableJson(semantic)).digest("hex");
}

function createBaselineRun(seed = 42) {
  const run = {
    run_summary: {
      prediction_id: "PRED-06",
      seed,
      protocol_version: "PRED-06_prereg_v1",
      verdict_hash: "",
      payload: { admissible: true, metric: 1 }
    },
    run_verdict: {
      prediction_id: "PRED-06",
      accepted: true,
      quarantine: false,
      reason: "baseline"
    }
  };
  run.run_summary.verdict_hash = payloadDigest(run);
  return run;
}

function injectTamper(baseline, type) {
  if (!TAMPER_TYPES.has(type)) throw new Error(`Unknown tamper type: ${type}`);
  if (type === "malformed_json") return "{not-valid-json";
  const copy = structuredClone(baseline);
  if (type === "hash_mismatch") copy.run_summary.payload.metric += 1;
  if (type === "hash_corruption") {
    const oldHash = copy.run_summary.verdict_hash;
    copy.run_summary.verdict_hash = (oldHash[0] === "0" ? "1" : "0") + oldHash.slice(1);
  }
  if (type === "protocol_violation_missing_field") delete copy.run_summary.protocol_version;
  return JSON.stringify(copy);
}

function injectSham(baseline) {
  const { run_summary, run_verdict } = baseline;
  return JSON.stringify({ run_verdict, run_summary: { note: "non-semantic control", ...run_summary } }, null, 2);
}

function adjudicateInjectedRun(run) {
  const reject = (reason) => ({ accepted: false, quarantine: true, reason });
  const summary = run?.run_summary;
  const verdict = run?.run_verdict;
  if (!summary || typeof summary !== "object" || !verdict || typeof verdict !== "object") {
    return reject("missing_required_artifact");
  }
  if (typeof summary.prediction_id !== "string" || !summary.prediction_id
      || !Number.isSafeInteger(summary.seed)
      || typeof summary.protocol_version !== "string" || !summary.protocol_version
      || !summary.payload || typeof summary.payload !== "object") {
    return reject("protocol_violation_missing_field");
  }
  if (typeof summary.verdict_hash !== "string" || !/^[a-f0-9]{64}$/.test(summary.verdict_hash)) {
    return reject("hash_corruption");
  }
  if (payloadDigest(run) !== summary.verdict_hash) return reject("hash_mismatch");
  return { accepted: true, quarantine: false, reason: "admissible" };
}

function verifyRunFile(file) {
  const bytes = fs.readFileSync(file, "utf8");
  let run;
  try {
    run = JSON.parse(bytes);
  } catch (error) {
    if (!(error instanceof SyntaxError)) throw error;
    return { accepted: false, quarantine: true, reason: "malformed_json" };
  }
  return adjudicateInjectedRun(run);
}

function selfTest() {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "qicn-tamper-"));
  try {
    const controls = {};
    const verifyBytes = (name, seed, bytes) => {
      const file = path.join(dir, `${name}-${seed}.json`);
      fs.writeFileSync(file, bytes, "utf8");
      return verifyRunFile(file);
    };
    for (const type of [...TAMPER_TYPES, "sham"]) {
      const sham = type === "sham";
      const expected = sham ? "admissible" : type === "hash_corruption" ? "hash_mismatch" : type;
      let passed = 0;
      const reasons = new Set();
      for (let seed = 1000; seed < 1030; seed++) {
        const baseline = createBaselineRun(seed);
        const result = verifyBytes(type, seed, sham ? injectSham(baseline) : injectTamper(baseline, type));
        reasons.add(result.reason);
        if (result.reason === expected && result.accepted === sham && result.quarantine === !sham) passed++;
      }
      controls[type] = { expected, reasons: [...reasons], passed, runs: 30 };
    }
    const passed = Object.values(controls).every((item) => item.passed === item.runs);
    const summary = {
      tamper_runs: TAMPER_TYPES.size * 30,
      tamper_rejected_or_quarantined: [...TAMPER_TYPES].reduce((sum, type) => sum + controls[type].passed, 0),
      sham_runs: controls.sham.runs,
      sham_accepted: controls.sham.passed,
      controls,
      decision: passed ? "self_test_pass" : "self_test_fail",
      external_support_certified: false,
      external_holdout_used: false
    };
    console.log(JSON.stringify(summary, null, 2));
    return passed ? 0 : 1;
  } finally {
    fs.rmSync(dir, { recursive: true });
  }
}

function main(args) {
  if (args.length === 1 && args[0] === "--self-test") return selfTest();
  const verify = args.length === 1 && args[0].match(/^--verify=(.+)$/);
  if (verify) {
    const result = verifyRunFile(verify[1]);
    console.log(JSON.stringify(result));
    return result.accepted ? 0 : 1;
  }
  console.error("Usage: node scripts/tamper-inject.js --self-test | --verify=<file>");
  return 1;
}

if (require.main === module) {
  try {
    process.exitCode = main(process.argv.slice(2));
  } catch (error) {
    if (error.code !== "ENOENT") throw error;
    console.error("Verification file not found.");
    process.exitCode = 1;
  }
}

module.exports = { TAMPER_TYPES, createBaselineRun, injectTamper, injectSham, adjudicateInjectedRun, verifyRunFile };
