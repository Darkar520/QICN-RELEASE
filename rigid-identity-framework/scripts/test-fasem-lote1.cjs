#!/usr/bin/env node
"use strict";

const POLICY_BOUNDARY = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false";

const { loopDeclarations } = require("./lib/research-gate.cjs");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { FRAMEWORK, REPO, BOUNDARY, readJson, withTemporaryDirectory } = require("./lib/phase1b-runtime.cjs");
const { evaluate, INVENTORY, V2_INDICES } = require("./verify-conservation-postmerge.cjs");
const pins = require("./lib/phase1b-conservation-pins.json");

const plan = "docs/ai-platform-outputs/repair-plans/RUTA6_PAQUETE_LEAN_Y_MECANIZACION_2026-11-14";
const bridge = "QICNLean.QICNM5ExactMatchBridge";
const ns = "QICNLean.M5ExactMatchBridge.";
const targets = new Map([
  ["basecore:lemma:the-typed-projection-is-non-expansive-l157", "projection_nonexpansive"],
  ["basecore:proposition:prop-q3verify", "prop_q3verify_complete"],
  ["basecore:theorem:prop-nonlocality", "nfd_obstructs_all_decoders"],
  ["paper1:proposition:prop-nonlocality", "late_branch_obstructs_cut"],
  ["paper1:theorem:thm-completeness", "coherent_full_metric_complete"],
  ["paper3:proposition:metric-completeness-rigid-identity-l150", "coherent_normalized_complete"]
]);
const read = file => fs.readFileSync(path.join(FRAMEWORK, file), "utf8");
const code = file => read(file).replace(/\/-[\s\S]*?-\/|--[^\n]*/gu, "");
const proofs = new Set(Array.from(code("lean/QICNLean/QICNM5ExactMatchBridge.lean")
  .matchAll(/^theorem (\w+)/gmu), m => ns + m[1]));
const counts = {
  EXACT_MATCH: 250, FINITE_OR_PARTIAL_KERNEL: 26, PENDING_MATHLIB: 170, EMPIRICAL_OR_PROTOCOL_BOUNDED: 16
};

function coverage(matrix) {
  assert.equal(matrix.target_count, 462);
  assert.equal(matrix.rows.length, 462);
  assert.deepEqual(matrix.counts, counts);
  const rows = new Map(matrix.rows.map(row => [row.registry_id, row]));
  assert.equal(rows.size, 462);
  for (const [key, count] of Object.entries(counts)) {
    assert.equal(matrix.rows.filter(row => row.classification === key).length, count);
  }
  for (const [id, name] of targets) {
    const row = rows.get(id);
    assert.equal(row?.classification, "EXACT_MATCH", id);
    assert.deepEqual(row.remaining_obligations, []);
    const linked = row.lean_witnesses.filter(w => w.module === bridge);
    assert.ok(linked.some(w => w.symbol === ns + name), id);
    for (const w of linked) assert.ok(proofs.has(w.symbol), w.symbol);
  }
  assert.equal(matrix.rows.filter(row => row.lean_witnesses.some(w => w.module === bridge)).length, 6);
}

function coverageControls() {
  const matrix = JSON.parse(read(plan + "/COVERAGE_MATRIX_419.json"));
  coverage(matrix);
  const md = read(plan + "/COVERAGE_MATRIX_419.md").split(/\r?\n/u);
  for (const [id, name] of targets) {
    const line = md.find(line => line.includes("`" + id + "`"));
    assert.ok(line.includes("| EXACT_MATCH |") && line.includes(ns + name) && !line.includes("Pendiente:"));
    const copy = structuredClone(matrix);
    const row = copy.rows.find(row => row.registry_id === id);
    row.remaining_obligations.push("incomplete");
    assert.throws(() => coverage(copy), assert.AssertionError);
    row.remaining_obligations.pop();
    row.lean_witnesses.find(w => w.symbol === ns + name).symbol += "_missing";
    assert.throws(() => coverage(copy), assert.AssertionError);
  }
  assert.throws(() => coverage({ ...matrix, target_count: 461 }), assert.AssertionError);
}

function auditControls() {
  const expected = [];
  for (const file of fs.readdirSync(path.join(FRAMEWORK, "lean/QICNLeanV2")).filter(s => s.endsWith(".lean"))) {
    const source = code("lean/QICNLeanV2/" + file);
    const namespace = source.match(/^namespace (\S+)/mu)[1];
    expected.push(...loopDeclarations(namespace, source));
    for (const [, name] of source.matchAll(/^(?:noncomputable )?(?:theorem|lemma|def|abbrev|structure) (\w+)/gmu)) {
      expected.push(namespace + "." + name);
    }
  }
  expected.sort();
  const later = ["MultivariableStopPassivity", "ProbingObstructions", "PassiveOpacityAndHomotopy",
    "WipingOutAndSynchronization", "GlobalIdentifiabilityAndZonotopes", "InfimumCoverage", "QICNBridgeCoverage",
    "ConvexWipingOutGeometry", "EllipsoidSynchronization", "InvasivenessDualityAndNonlinearProbing",
    "NoisyM4Identifiability", "MultiRateSeparation", "C1WipingOutTrichotomy", "DestructiveReadoutAndAmortization",
    "PlasticDissipationIQC", "NonPassiveClosedLoopIQC",
    "RegionalIncrementalStop", "RobustForceSynthesis"];
  const historical = expected.filter(name =>
    !later.some(moduleName => name.startsWith("QICNLeanV2." + moduleName + ".")));
  assert.equal(historical.length, 178);
  assert.equal(expected.length, 700);
  assert.equal(new Set(expected).size, expected.length);
  const added = expected.filter(name => name.startsWith("QICNLeanV2.PureIntegratorStopPassivity."));
  assert.equal(added.length, 47);
  const check = text => assert.deepEqual(
    Array.from(text.matchAll(/^#print axioms (\S+)/gmu), m => m[1]).sort(), expected);
  const audit = read("lean/AuditQICNLeanV2.lean");
  check(audit);
  const line = "#print axioms " + added[0];
  assert.throws(() => check(audit.replace(line, "")), assert.AssertionError);
  assert.throws(() => check(audit + "\n" + line), assert.AssertionError);
  return expected.length;
}

function conservationControls(root) {
  const files = Object.keys(readJson(path.join(REPO, INVENTORY)).files);
  for (const file of [INVENTORY, ...V2_INDICES, ...files]) {
    if (file.includes("/monolithic/build/sections/")) continue;
    const dest = path.join(root, file);
    fs.mkdirSync(path.dirname(dest), { recursive: true });
    fs.copyFileSync(path.join(REPO, file), dest);
  }
  assert.equal(pins.paper4_paper10_revision, "256de5ad7aeab5f75c2934b13ed68e52d81972ad");
  assert.equal(pins.schema, "qicn.phase1b.conservation-pins.v14");
  assert.equal(pins.lote_ab_revision, "a281c480c184c0e03512e1eecd29ab8f9ddec3ac");
  assert.equal(pins.p1_paper1_basecore_revision, "2552a8cab82ed63f2c6330b440082add591f85bd");
  assert.equal(pins.p0cd_revision, "2769f0f07b7279425512421032f417e0b26dcbf2");
  assert.equal(pins.p0ab_revision, "0a13d17daca27bcc69b551c94de80d35526bf5d5");
  assert.equal(pins.phaseM_revision, "2f56ac7adcfb9f2a51c43e1393ea3510e71d1ef6");
  const upgrades = Object.keys(pins.authorized_lote_ab_upgrades);
  assert.deepEqual(upgrades.slice().sort(), Object.keys(pins.authorized_p1_paper1_basecore_upgrades).sort());
  assert.deepEqual(upgrades.slice().sort(), Object.keys(pins.authorized_p0cd_upgrades).sort());
  assert.deepEqual(upgrades.slice().sort(), Object.keys(pins.authorized_p0ab_upgrades).sort());
  assert.deepEqual(upgrades.slice().sort(), Object.keys(pins.authorized_phaseM_lote1_upgrades).sort());
  for (const file of upgrades) {
    const chain = [pins.authorized_phaseM_lote1_upgrades, pins.authorized_p0ab_upgrades,
      pins.authorized_p0cd_upgrades, pins.authorized_p1_paper1_basecore_upgrades, pins.authorized_lote_ab_upgrades,
      pins.authorized_paper4_paper10_upgrades, pins.authorized_p2_p3_p4_upgrades];
    for (let i = 1; i < chain.length; i++) {
      assert.equal(chain[i][file].previous_git_sha256, chain[i - 1][file].approved_git_sha256);
      assert.equal(chain[i][file].previous_disk_sha256, chain[i - 1][file].approved_disk_sha256);
    }
  }
  assert.equal(upgrades.length, 3);
  assert.deepEqual(Object.keys(pins.authorized_p2_p3_p4_upgrades).sort(), upgrades.slice().sort());
  const latest = Object.keys(pins.authorized_paper4_paper10_upgrades);
  assert.deepEqual(latest.slice().sort(), [...upgrades, "rigid-identity-framework/scripts/lib/independent-block-inference.js"].sort());
  const frozen = "rigid-identity-framework/lean/QICNLean/QICNTypedBanachWitness.lean";
  assert.ok(files.includes(frozen));
  for (const stage of [pins.authorized_phase1_upgrades, pins.authorized_phase2_upgrades,
    pins.authorized_phaseM_lote1_upgrades, pins.authorized_p0ab_upgrades,
      pins.authorized_p0cd_upgrades, pins.authorized_p1_paper1_basecore_upgrades, pins.authorized_lote_ab_upgrades,
      pins.authorized_paper4_paper10_upgrades, pins.authorized_p2_p3_p4_upgrades]) assert.ok(!Object.hasOwn(stage, frozen));
  let rejected = 0;
  for (const eol of ["\n", "\r\n"]) {
    for (const file of [...latest, ...V2_INDICES]) {
      const dest = path.join(root, file);
      fs.writeFileSync(dest, fs.readFileSync(dest, "utf8").replace(/\r?\n/gu, eol));
    }
    const clean = evaluate(root, true);
    assert.equal(clean.verdict, "POSTMERGE_CONSERVATION_PASS");
    assert.deepEqual([clean.tracked_immutable, clean.authorized_upgrades], [420, 15]);
    assert.equal(clean.authorized_p0ab_upgrades.length, 3);
    for (const { path: file, status, ...pin } of clean.authorized_p0ab_upgrades) {
      assert.deepEqual(pin, pins.authorized_p0ab_upgrades[file]);
      assert.equal(status, eol === "\n" ? "EXACT_DISK_MATCH" : "LF_NORMALIZED_MATCH");
    }
    assert.equal(clean.authorized_p0cd_upgrades.length, 3);
    for (const { path: file, status, ...pin } of clean.authorized_p0cd_upgrades) {
      assert.deepEqual(pin, pins.authorized_p0cd_upgrades[file]);
      assert.equal(status, eol === "\n" ? "EXACT_DISK_MATCH" : "LF_NORMALIZED_MATCH");
    }
    assert.equal(clean.authorized_p1_paper1_basecore_upgrades.length, 3);
    for (const { path: file, status, ...pin } of clean.authorized_p1_paper1_basecore_upgrades) {
      assert.deepEqual(pin, pins.authorized_p1_paper1_basecore_upgrades[file]);
      assert.equal(status, eol === "\n" ? "EXACT_DISK_MATCH" : "LF_NORMALIZED_MATCH");
    }
    assert.equal(clean.authorized_lote_ab_upgrades.length, 3);
    for (const { path: file, status, ...pin } of clean.authorized_lote_ab_upgrades) {
      assert.deepEqual(pin, pins.authorized_lote_ab_upgrades[file]);
      assert.equal(status, eol === "\n" ? "EXACT_DISK_MATCH" : "LF_NORMALIZED_MATCH");
    }
    assert.equal(clean.authorized_p2_p3_p4_upgrades.length, 3);
    for (const { path: file, status, ...pin } of clean.authorized_p2_p3_p4_upgrades) {
      assert.deepEqual(pin, pins.authorized_p2_p3_p4_upgrades[file]);
      const previous = pins.authorized_paper4_paper10_upgrades[file];
      assert.equal(pin.previous_git_sha256, previous.approved_git_sha256);
      assert.equal(pin.previous_disk_sha256, previous.approved_disk_sha256);
      assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
    }
    assert.equal(clean.authorized_paper4_paper10_upgrades.length, 4);
    for (const { path: file, status, ...pin } of clean.authorized_paper4_paper10_upgrades) {
      assert.deepEqual(pin, pins.authorized_paper4_paper10_upgrades[file]);
      assert.equal(status, eol === "\n" ? "EXACT_DISK_MATCH" : "LF_NORMALIZED_MATCH");
    }
    assert.equal(clean.authorized_phaseM_lote1_upgrades.length, 3);
    assert.ok(clean.authorized_phaseM_lote1_upgrades.every(row =>
      row.status === (eol === "\n" ? "EXACT_DISK_MATCH" : "LF_NORMALIZED_MATCH")));
    assert.equal(clean.authorized_veta6_upgrades.length, 4);
    for (const row of clean.authorized_veta6_upgrades) {
      assert.equal(row.status, eol === "\n" ? "EXACT_DISK_MATCH" : "LF_NORMALIZED_MATCH");
    }
    assert.equal(clean.authorized_veta5_upgrades.length, 4);
    for (const row of clean.authorized_veta5_upgrades) {
      assert.equal(row.status, eol === "\n" ? "EXACT_DISK_MATCH" : "LF_NORMALIZED_MATCH");
    }
    assert.equal(clean.authorized_veta4_upgrades.length, 4);
    for (const row of clean.authorized_veta4_upgrades) {
      assert.equal(row.status, eol === "\n" ? "EXACT_DISK_MATCH" : "LF_NORMALIZED_MATCH");
    }
    assert.equal(clean.authorized_veta1_upgrades.length, 4);
    for (const row of clean.authorized_veta1_upgrades) {
      assert.equal(row.status, eol === "\n" ? "EXACT_DISK_MATCH" : "LF_NORMALIZED_MATCH");
    }
    assert.equal(clean.authorized_veta2_veta3_upgrades.length, 4);
    for (const row of clean.authorized_veta2_veta3_upgrades) {
      assert.equal(row.status, eol === "\n" ? "EXACT_DISK_MATCH" : "LF_NORMALIZED_MATCH");
    }
    for (const file of [frozen, ...latest, ...V2_INDICES]) {
      const dest = path.join(root, file);
      const original = fs.readFileSync(dest);
      const altered = Buffer.from(original);
      altered[0] ^= 1;
      fs.writeFileSync(dest, altered);
      const report = evaluate(root, true);
      assert.equal(report.verdict, "POSTMERGE_CONSERVATION_FAIL");
      assert.deepEqual(report.failures.map(e => [e.path, e.reason]), [[file, "CONTENT_MISMATCH"]]);
      rejected++;
      fs.writeFileSync(dest, original);
    }
  }
  return rejected;
}

coverageControls();
const audited = auditControls();
const rejected = withTemporaryDirectory("qicn-fasem-lote1-", conservationControls);
console.log(JSON.stringify({ policy_boundary: POLICY_BOUNDARY, verdict: "FASEM_LOTE1_PASS", promoted: targets.size, audited, rejected, ...BOUNDARY }));
