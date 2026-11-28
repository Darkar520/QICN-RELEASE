"use strict";

const crypto = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");
const { spawnSync } = require("node:child_process");
const { isDigest, readJson, writeJson } = require("../lib/campaign-provenance");

const PENDING = "PROSPECTIVE_PENDING_HARDWARE_ACQUISITION";
const FREEZE = ["calibration_4b_plan", "plant_uncertainty_cert", "eb_extension_config"];
const ACQUISITION = ["bench_physical_telemetry", "independence_record"];
const PREFIX = "paso4b-freeze-sha256:";
const SCHEMA = "qicn.paso4b.extension.v1";

class Blocked extends Error {
  constructor(reason, detail) {
    super(reason);
    this.reason = reason;
    this.detail = detail;
  }
}

function requireGate(condition, reason, detail) {
  if (!condition) throw new Blocked(reason, detail);
}

const sha256 = bytes => crypto.createHash("sha256").update(bytes).digest("hex");
const readBytes = (dir, name) => fs.readFileSync(path.join(dir, name + ".json"));
const fileDigest = (dir, name) => sha256(readBytes(dir, name));
const loadJson = (dir, name) => readJson(dir, name + ".json");
const saveJson = (dir, name, data) => writeJson(dir, name + ".json", data);

function createManifest(directory, phase, files) {
  const name = phase + "_extension_manifest";
  const entries = Object.fromEntries(files.map(key => [key, fileDigest(directory, key)]));
  saveJson(directory, name, { schema: SCHEMA, phase, files: entries });
  return fileDigest(directory, name);
}

function boundFiles(directory, phase, digest, files) {
  const code = "BLOCKED_EXTENSION_" + phase.toUpperCase() + "_SHA256";
  const name = phase + "_extension_manifest";
  requireGate(isDigest(digest), code);
  try {
    const bytes = readBytes(directory, name);
    requireGate(sha256(bytes) === digest, code, name);
    const manifest = JSON.parse(bytes);
    requireGate(manifest.schema === SCHEMA && manifest.phase === phase
      && Object.keys(manifest.files).length === files.length, code, name);
    const documents = Object.fromEntries(files.map(key => {
      const content = readBytes(directory, key);
      requireGate(sha256(content) === manifest.files[key], code, key);
      return [key, JSON.parse(content)];
    }));
    return { documents, digests: manifest.files };
  } catch (error) {
    if (error instanceof Blocked) throw error;
    throw new Blocked(code, error.message);
  }
}

function analyze(operation, payload, program = "analysis.py") {
  const result = spawnSync(process.env.QICN_4B_PYTHON || (process.platform === "win32" ? "python" : "python3"),
    ["-B", path.join(__dirname, program), operation], {
      input: JSON.stringify(payload), encoding: "utf8", maxBuffer: 256 * 1024 * 1024,
      env: { ...process.env, PYTHONUTF8: "1" }
    });
  requireGate(!result.error && result.stdout, "BLOCKED_EXTENSION_ANALYZER",
    result.error?.message ?? result.stderr);
  const report = JSON.parse(result.stdout);
  requireGate(result.status === 0, report.blocked ?? "BLOCKED_EXTENSION_ANALYZER", report.detail);
  return report;
}

function outsideRepository(value) {
  requireGate(typeof value === "string" && !!value.trim(), "BLOCKED_ISOLATED_OUTPUT_REQUIRED");
  const output = path.resolve(value);
  const root = fs.realpathSync(path.join(__dirname, "../../.."));
  const actual = path.join(fs.realpathSync(path.dirname(output)), path.basename(output));
  const relative = path.relative(root, actual);
  requireGate(relative === ".." || relative.startsWith(".." + path.sep) || path.isAbsolute(relative),
    "BLOCKED_ISOLATED_OUTPUT_REQUIRED");
  return actual;
}

function freshOutput(value) {
  const actual = outsideRepository(value);
  fs.mkdirSync(actual);
  return actual;
}

function command(action) {
  try {
    const result = action();
    console.log(JSON.stringify(result));
  } catch (error) {
    console.log(JSON.stringify({
      verdict: error.reason ?? "BLOCKED_EXTENSION_INPUT",
      ...(error.detail || !error.reason ? { detail: error.detail ?? error.message } : {}),
      external_holdout_used: false, external_support_certified: false
    }));
    process.exitCode = 2;
  }
}

module.exports = { SCHEMA, PENDING, FREEZE, ACQUISITION, PREFIX, Blocked, requireGate,
  sha256, readBytes, fileDigest, loadJson, saveJson, createManifest, boundFiles, analyze,
  outsideRepository, freshOutput, command };
