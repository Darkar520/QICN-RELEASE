"use strict";

const POLICY_BOUNDARY = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false";

const { loopDeclarations } = require("./lib/research-gate.cjs");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { FRAMEWORK, REPO, BOUNDARY, lfText, parseFlags, readJson, run, sha256, withTemporaryDirectory } =
  require("./lib/phase1b-runtime.cjs");
const { INVENTORY, V2_INDICES, evaluate } = require("./verify-conservation-postmerge.cjs");
const pins = require("./lib/phase1b-conservation-pins.json");
const { extractFormalEnvironments, extractMacroDefinitions } = require("./registry-lib");

const read = file => fs.readFileSync(path.join(FRAMEWORK, file), "utf8");
const matrixPath = "docs/ai-platform-outputs/repair-plans/RUTA6_PAQUETE_LEAN_Y_MECANIZACION_2026-11-14/COVERAGE_MATRIX_419";
const targets = new Set(["theorem", "proposition", "lemma", "corollary"]);
const jsonl = text => text.trimEnd().split(/\r?\n/u).map(line => JSON.parse(line));

function historical(file) {
  const git = run("git", ["show", pins.phase1_revision + ":rigid-identity-framework/" + file], REPO);
  assert.equal(git.status, 0, git.stderr);
  return git.stdout;
}

function registryControls() {
  const file = "registry/theorems.jsonl";
  const payload = lfText(fs.readFileSync(path.join(FRAMEWORK, file)));
  assert.ok(payload);
  const records = jsonl(payload);
  const before = jsonl(historical(file));
  assert.equal(records.length, 952);
  assert.deepEqual(records.map(row => row.id), before.map(row => row.id));
  const extracted = extractFormalEnvironments(FRAMEWORK);
  // The standalone V2 foundations have their own corpus outside the v1 FCR.
  const v2 = row => row.location.file.startsWith("v2/tex/");
  assert.equal(extracted.filter(v2).length, 6);
  assert.equal(extractMacroDefinitions(FRAMEWORK).filter(v2).length, 4);
  const sources = extracted.filter(row => !v2(row));
  assert.equal(sources.length, records.length);
  const matrix = JSON.parse(read(matrixPath + ".json"));
  const md = read(matrixPath + ".md");
  assert.equal(matrix.registry_sha256, sha256(payload));
  assert.ok(md.includes(matrix.registry_sha256));
  const byId = new Map(matrix.rows.map(row => [row.registry_id, row]));
  assert.equal(byId.size, matrix.rows.length);
  assert.equal(byId.size, 462);
  const revisions = [];
  for (const [i, record] of records.entries()) {
    const source = sources[i];
    const fields = ["location", "type", "label", "statement_tex", "proof"];
    if (/^basecore\/core\/sections\/(?:01|03|07)_/u.test(source.location.file)) {
      fields.push("id", "refs", "depends_on");
    }
    for (const key of fields) assert.deepEqual(record[key], source[key], record.id + " " + key);
    if (before[i].type !== record.type) {
      assert.equal(record.history.at(-1).action, "phase2a_f11_reclassification");
      assert.equal(before[i].type, "theorem");
      revisions.push(record.label);
    }
    if (["basecore:definition:constant-subspace-l172", "basecore:definition:def-iri"].includes(record.id)) {
      assert.ok(record.label);
      assert.equal(record.history.at(-1).action, "phase2a_f12_mathematical_revision_v1");
    }
    assert.equal(byId.has(record.id), targets.has(record.type));
    if (byId.has(record.id)) {
      const row = byId.get(record.id);
      verifyRow(record, row);
      assert.deepEqual(row.target_dependency_ids, record.depends_on.filter(id => byId.has(id)));
      assert.deepEqual(row.other_registry_dependency_ids, record.depends_on.filter(id => !byId.has(id)));
    }
  }
  assert.deepEqual(revisions, ["thm:noncollapse", "prop:nonlocality", "thm:rupture",
    "thm:invariant-basis-minimality", "cor:certified-criterion-membership"]);
  const nfd = records.find(row => row.id === "basecore:theorem:prop-nonlocality");
  assert.equal(nfd.type, "proposition");
  const row = byId.get(nfd.id);
  for (const mutation of [{ type: "theorem" }, { registry_id: "renamed" }, { source: {} },
    { source_statement_tex: row.source_statement_tex + " " }, { source_statement_sha256: "0".repeat(64) }]) {
    assert.throws(() => verifyRow(nfd, { ...row, ...mutation }), assert.AssertionError);
  }
}

function verifyRow(record, row) {
  assert.equal(row.registry_id, record.id);
  assert.equal(row.type, record.type);
  assert.equal(row.label, record.label);
  assert.deepEqual(row.source, record.location);
  assert.equal(row.source_statement_tex, record.statement_tex);
  assert.equal(row.source_statement_sha256, sha256(record.statement_tex));
}

function auditControls() {
  const audit = "lean/AuditQICNLeanV2.lean";
  const names = text => Array.from(text.matchAll(/^#print axioms (\S+)/gmu), m => m[1]).sort();
  const initial = names(historical(audit));
  assert.equal(initial.length, 98);
  const declared = [];
  for (const file of fs.readdirSync(path.join(FRAMEWORK, "lean/QICNLeanV2"))) {
    if (!file.endsWith(".lean")) continue;
    const text = read("lean/QICNLeanV2/" + file);
    const namespace = text.match(/^namespace (\S+)/mu)[1];
    declared.push(...loopDeclarations(namespace, text));
    for (const [, name] of text.matchAll(/^(?:noncomputable )?(?:theorem|lemma|def|structure|abbrev) (\w+)/gmu)) {
      declared.push(namespace + "." + name);
    }
  }
  const expected = declared.sort();
  assert.equal(expected.length, 700);
  function verifyAudit(text) {
    const actual = names(text);
    assert.ok(initial.every(name => actual.includes(name)));
    assert.deepEqual(actual, expected);
  }
  const text = read(audit);
  const bridge = "#print axioms QICNLeanV2.StopPassivity.proximal_equation";
  assert.ok(text.includes(bridge));
  verifyAudit(text);
  const projection = "#print axioms QICNLeanV2.NonPassiveClosedLoopIQC.Loop.plant";
  assert.throws(() => verifyAudit(text.replace(projection, "")), assert.AssertionError);
  assert.throws(() => verifyAudit(text + "\n" + projection), assert.AssertionError);
  assert.throws(() => verifyAudit(text.replace(bridge, "")), assert.AssertionError);
  assert.throws(() => verifyAudit(text + "\n" + bridge), assert.AssertionError);
  return expected.length;
}

function conservationControls(root) {
  const files = Object.keys(readJson(path.join(REPO, INVENTORY)).files);
  for (const file of [INVENTORY, ...V2_INDICES, ...files]) {
    if (file.includes("/monolithic/build/sections/")) continue;
    const target = path.join(root, file);
    fs.mkdirSync(path.dirname(target), { recursive: true });
    fs.copyFileSync(path.join(REPO, file), target);
  }
  assert.equal(evaluate(root, true).verdict, "POSTMERGE_CONSERVATION_PASS");
  const upgrades = Object.keys(pins.authorized_phase2_upgrades);
  const frozen = "rigid-identity-framework/scripts/paso4b/closed_loop_stop_models.py";
  assert.ok(files.includes(frozen) && !upgrades.includes(frozen));
  for (const file of [frozen, ...upgrades]) {
    const target = path.join(root, file);
    const bytes = fs.readFileSync(target);
    const mutated = Buffer.from(bytes);
    mutated[0] ^= 1;
    fs.writeFileSync(target, mutated);
    const failure = evaluate(root, true);
    assert.equal(failure.verdict, "POSTMERGE_CONSERVATION_FAIL");
    assert.deepEqual(failure.failures.map(f => [f.path, f.reason]), [[file, "CONTENT_MISMATCH"]]);
    fs.writeFileSync(target, bytes);
  }
  for (const file of upgrades) {
    const target = path.join(root, file);
    fs.writeFileSync(target, fs.readFileSync(target, "utf8").replace(/\r?\n/gu, "\r\n"));
  }
  const crlf = evaluate(root, true);
  assert.equal(crlf.verdict, "POSTMERGE_CONSERVATION_PASS");
  assert.ok(crlf.authorized_phase2_upgrades.every(row => row.status === "LF_NORMALIZED_MATCH"));
  return upgrades.length + 1;
}

function numeric(required) {
  const venv = process.env.QICN_PY_VENV;
  if (!venv && !required) return "NOT_RUN_NO_VENV";
  const python = venv ? path.join(venv, process.platform === "win32" ? "Scripts/python.exe" : "bin/python") : "python3";
  const result = run(python, ["-B", "scripts/paso4b/test_proximal_phase2a.py"], FRAMEWORK,
    { ...process.env, JAX_PLATFORMS: "cpu", OPENBLAS_NUM_THREADS: "1" });
  assert.equal(result.status, 0, result.stderr || result.error?.message);
  const receipt = JSON.parse(result.stdout);
  assert.equal(receipt.verdict, "PROXIMAL_FLOAT64_PASS");
  for (const [key, value] of Object.entries(BOUNDARY)) assert.equal(receipt[key], value);
  return receipt;
}

const options = parseFlags(process.argv.slice(2), { numeric: "switch" });
registryControls();
const audited = auditControls();
const rejected = withTemporaryDirectory("qicn-phase2a-", conservationControls);
const numerical = numeric(options.numeric);
console.log(JSON.stringify({ policy_boundary: POLICY_BOUNDARY, verdict: "PHASE_2A_MATH_BRIDGE_PASS", audited, rejected, numerical, ...BOUNDARY }));
