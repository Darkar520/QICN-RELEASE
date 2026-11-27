"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { createHash } = require("node:crypto");
const { execFileSync, spawnSync } = require("node:child_process");

const ROOT = path.resolve(__dirname, "..", "..");
const INNER = "rigid-identity-framework";
const DOSSIER = `${INNER}/docs/ai-platform-outputs/repair-plans/FRENTE_D_FRONTERA_CIENTIFICA_2026-11-24/REFUERZO`;
const rawVerdicts = { 26: "INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY", 27: "BLOCKED_MULTIPLE_GATES",
  28: "BLOCKED_MULTIPLE_GATES", 30: "BLOCKED_MULTIPLE_GATES", 31: "BLOCKED_FOUNDATION_FIRST_GATES" };
const read = file => JSON.parse(fs.readFileSync(file, "utf8"));
const sha = bytes => createHash("sha256").update(bytes).digest("hex");
const fileHash = file => sha(fs.readFileSync(file));
const git = (...args) => execFileSync("git", args, { cwd: ROOT, maxBuffer: 16 * 1024 * 1024 }).toString("utf8");

function verifyConservation(directory, baseline) {
  for (const [file, expected] of Object.entries(baseline.files)) {
    assert.equal(fileHash(path.join(directory, file)), expected, `Protected bytes changed: ${file}`);
  }
}

function snapshot(candidate) {
  const files = [...new Set(git("ls-files", "-z", "--cached", "--others", "--exclude-standard").split("\0").filter(Boolean))];
  const hashes = {};
  for (const file of files.sort()) {
    assert(!/(?:^|\/)\.lake(?:\/|$)/.test(file), "Lean junction is out of scope");
    const src = path.join(ROOT, file);
    const dst = path.join(candidate, file);
    assert(fs.lstatSync(src).isFile(), `Expected ordinary source file: ${file}`);
    fs.mkdirSync(path.dirname(dst), { recursive: true });
    fs.copyFileSync(src, dst);
    hashes[file] = fileHash(src);
    assert.equal(fileHash(dst), hashes[file], `Snapshot bytes differ: ${file}`);
  }
  return hashes;
}

function run(output) {
  const normalized = path.resolve(output);
  const relative = path.relative(ROOT, normalized);
  if (relative === "" || (!relative.startsWith(".." + path.sep) && !path.isAbsolute(relative))) {
    throw Error("Use a new isolated output directory outside the repository");
  }
  fs.mkdirSync(normalized);
  const candidate = path.join(normalized, "candidate");
  const logs = path.join(normalized, "logs");
  const tmp = path.join(normalized, "tmp");
  fs.mkdirSync(logs);
  fs.mkdirSync(tmp);
  const baseline = read(path.join(ROOT, DOSSIER, "CONSERVACION.json"));
  assert.equal(git("merge-base", "HEAD", baseline.base_commit).trim(), baseline.base_commit);
  verifyConservation(ROOT, baseline);
  const hashes = snapshot(candidate);
  verifyConservation(candidate, baseline);
  fs.writeFileSync(path.join(normalized, "snapshot-sha256.json"), JSON.stringify(hashes, null, 2) + "\n");
  const env = { ...process.env, TEMP: tmp, TMP: tmp, TMPDIR: tmp, npm_config_cache: path.join(tmp, "npm-cache"),
    QICN_GOVERNANCE_BLINDED: "true", PYTHONDONTWRITEBYTECODE: "1", PYTHONUTF8: "1" };
  const receipt = { base_commit: baseline.base_commit, external_support_certified: false, result: "IN_PROGRESS",
    snapshot_files: Object.keys(hashes).length, snapshot_manifest_sha256: fileHash(path.join(normalized, "snapshot-sha256.json")),
    conserved_files: Object.keys(baseline.files).length, active_lean_sources: baseline.active_lean_sources, gates: [] };
  const writeReceipt = () => fs.writeFileSync(path.join(normalized, "VERIFICACION_FINAL.json"), JSON.stringify(receipt, null, 2) + "\n");

  function gate(id, label, args, fromRoot = false) {
    console.log(id);
    const cwd = fromRoot ? candidate : path.join(candidate, INNER);
    const executable = label === "node" ? process.execPath : process.platform === "win32" ? "cmd.exe" : "npm";
    const childArgs = label === "npm" && process.platform === "win32" ? ["/d", "/c", "npm.cmd", ...args] : args;
    const result = spawnSync(executable, childArgs, { cwd, env, maxBuffer: 16 * 1024 * 1024 });
    const log = `logs/${id}.log`;
    const data = Buffer.concat([result.stdout ?? Buffer.alloc(0), result.stderr ?? Buffer.alloc(0),
      Buffer.from(result.error?.message ?? "")]);
    fs.writeFileSync(path.join(normalized, log), data);
    const redact = line => line.replace(/(?:[A-Za-z]:[\\/]|file:\/\/\/)[^\r\n]*/g, "[absolute path in raw log]");
    const raw = data.toString("utf8");
    receipt.gates.push({ id, cwd: fromRoot ? "." : INNER, command: [label, ...args.map(arg => path.isAbsolute(arg)
      ? `<isolated-output>/${path.relative(normalized, arg).split(path.sep).join("/")}` : arg)],
      exit_code: result.status, raw_log: log, sha256: sha(data), output_tail: raw.trim().split(/\r?\n/).slice(-12).map(redact) });
    writeReceipt();
    if (result.status !== 0) throw Error(`Mandatory gate ${id} failed (${result.status}); inspect ${log}`);
    return raw;
  }

  try {
    for (const name of ["canonical-integrity", "claim-registry", "canonical-release"]) {
      gate(`root-${name}`, "node", [`scripts/verify-${name}.cjs`], true);
    }
    const release = gate("verify-release", "npm", ["run", "verify:release"]);
    assert.match(release, /PASS; passed=6\/6/);
    const reports = path.join(candidate, INNER, "docs", "reports");
    receipt.legacy_verdicts = {};
    for (const [version, expected] of Object.entries(rawVerdicts)) {
      const file = `docs/reports/SESSION_ZERO_SYNTHETIC_FIXTURE_ADJUDICATION_v${version}.json`;
      const report = read(path.join(candidate, INNER, file));
      assert.equal(report.verdict, expected);
      assert.equal(report.external_support_certified, false);
      receipt.legacy_verdicts[`v${version}`] = { verdict: report.verdict, external_support_certified: false,
        raw_report: `candidate/${INNER}/${file}`, sha256: fileHash(path.join(reports, path.basename(file))) };
    }
    for (const script of ["verify:corpus-registry", "verify:macro-registry", "verify:prediction-registry",
      "verify:preregistration-coverage", "lint:nonclaims", "audit:semantic-inflation", "verify:math", "verify:prose",
      "verify:lean:coverage", "test:front-d", "verify:campaign-schema"]) {
      const stdout = gate(script.replaceAll(":", "-"), "npm", ["run", script]);
      if (script === "verify:math") {
        const count = stdout.split(/\r?\n/).filter(line => line.endsWith(": PASS")).length;
        assert(count >= 38);
        receipt.mathematical_regressions = count;
      }
    }
    const campaign = path.join(normalized, "campaign");
    gate("campaign", "node", ["scripts/run-external-campaign-kit.js", "--self-test", "--output", campaign]);
    gate("schema-positive-bundle", "node", ["scripts/validate-campaign-schema.js", path.join(campaign, "positive")]);
    const summary = read(path.join(campaign, "suite-summary.json"));
    const positive = read(path.join(campaign, "positive-report.json"));
    assert.equal(summary.negative_rejections, summary.negative_trials);
    assert(summary.negative_trials > 27);
    assert.equal(positive.verdict, "TECHNICAL_GATES_CLEAR_INTERNAL_DRY_RUN");
    assert.equal(positive.external_support_certified, false);
    receipt.campaign = { evidence_label: positive.evidence_label, verdict: positive.verdict, raw_report: "campaign/positive-report.json",
      raw_report_sha256: fileHash(path.join(campaign, "positive-report.json")), raw_suite: "campaign/suite-summary.json",
      raw_suite_sha256: fileHash(path.join(campaign, "suite-summary.json")), blocks: positive.operational_measurements.independentBlocks,
      alpha_allocation: positive.alpha_allocation, leak_upper: positive.assignment_risk.inference.leakUpper,
      v31_blockers: positive.legacy_v31_diagnostic.technical_blockers,
      finite_bridge: { h2: positive.finite_bridge_certificate.h2.ok, rounded: positive.finite_bridge_certificate.h2.roundedEstimatorMeetsBudget,
        h4: positive.finite_bridge_certificate.h4.ok,
        constants: Object.fromEntries(Object.entries(positive.finite_bridge_certificate.h2.constants).map(([id, value]) =>
          [id, { omega: value.omega_i, lipschitz: value.K_i, epsilon: value.epsilon_i }])) },
      operational_screens: Object.fromEntries(Object.entries(positive.operational_measurements.estimates).map(([id, value]) => [id, value.status])),
      negative_rejected: summary.negative_rejections,
      negative_designated_v31: summary.negative_controls.filter(control => control.raw_v31_blockers?.includes(control.expected)).length,
      negative_any_v31_blocker: summary.negative_controls.filter(control => control.raw_v31_blockers?.length).length,
      negative_controls: summary.negative_controls };
    verifyConservation(candidate, baseline);
    verifyConservation(ROOT, baseline);
    for (const [file, hash] of Object.entries(hashes)) assert.equal(fileHash(path.join(ROOT, file)), hash, `Source drift: ${file}`);
    const frozen = Object.keys(baseline.files);
    const find = expression => path.join(ROOT, frozen.find(file => expression.test(file)));
    const cn3 = read(find(/\/CN3_SOURCE_CONTRACT\.json$/)).historical_v1.stage0_memory_reproduction;
    const h4 = read(find(/v27_BRIDGE_H2_H4_COMPLETION\.json$/)).bridge_certificate.operational_H4_verification.margin_excess;
    const matrix = read(find(/\/COVERAGE_MATRIX_419\.json$/));
    assert.equal(cn3.cn3_erased_history, false);
    assert(Math.abs(h4 + 0.45) < 1e-14);
    assert.equal(matrix.counts.EMPIRICAL_OR_PROTOCOL_BOUNDED, 16);
    receipt.historical = { cn3_erased_history: false, h4_margin_excess: h4, empirical_or_protocol_bounded: 16 };
    receipt.result = "PASS";
    writeReceipt();
  } catch (error) {
    receipt.result = "FAIL";
    receipt.error = error.message;
    writeReceipt();
    throw error;
  }
}

const [flag, output] = process.argv.slice(2);
if (flag !== "--output" || !output) throw Error("Use --output <new-isolated-directory>");
run(output);
