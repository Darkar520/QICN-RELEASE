"use strict";

const POLICY_BOUNDARY = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { execFileSync, spawnSync } = require("node:child_process");
const { sha256, FRAMEWORK, BOUNDARY, withTemporaryDirectory } = require("./lib/phase1b-runtime.cjs");
const { evaluateMeasurements, INVARIANT_IDS } = require("./lib/operational-measurements.js");

const lf = text => text.replace(/\r\n/gu, "\n");
const read = file => lf(fs.readFileSync(path.join(FRAMEWORK, file), "utf8"));
const modules = [
  ["QICNLeanV2", "InfimumCoverage", "InfimumCoverage", "fc84789689ec61b9991d08436169d682815e991914ab66e546b3ecc44e4b79ef"],
  ["QICNLeanV2", "QICNBridgeCoverage", "QICNBridgeCoverage", "7f00c478cad5d8e3eb9e916dbfeb7f6118393abb6d542f9c9efd1a9d3228de61"],
  ["QICNLean", "QICNSigma1Emergence", "Sigma1Emergence", "b9984d083fc3ccf6c3281364daeaee9a1136bea1cf348e3a88ff376263cda4dd"]
];
const matrix = "docs/ai-platform-outputs/repair-plans/RUTA6_PAQUETE_LEAN_Y_MECANIZACION_2026-11-14/COVERAGE_MATRIX_419";
const targets = {
  "theorem:thm-sigma-common-fixed-point": "sigma_comm_common_fixed_point",
  "theorem:thm-sigma-approximate-displacement": "sigma_approx_comm_displacement",
  "proposition:prop-sigma-not-entailed": "no_common_blocks_comm",
  "theorem:thm-sigma-chain": "sigma_chain_strictness",
  "corollary:cor-infinite-cop-nonentailed": "asymEpoch_cop_blocks_sigma1_comm",
  "proposition:prop-sigma-tower-defect-floor": "sigma_tower_defect_floor"
};
const sources = modules.map(([lib, file]) => read(`lean/${lib}/${file}.lean`));
const audit = read("lean/AuditQICNLeanV2.lean");

// Pin complete declarations including multiline statements, proof terms and local instances.
// A theorem name alone would also accept a vacuous or weakened contract.
function validate(i, raw) {
  const [lib, name, ns, digest] = modules[i];
  const text = lf(raw);
  assert.ok(text.includes("namespace " + lib + "." + ns + "\n"));
  assert.doesNotMatch(text, /\b(?:sorry|sorryAx|admit|axiom|unsafe|native_decide)\b/u);
  if (i !== 2) assert.doesNotMatch(text, /\bimport\s+QICNLean\b/u);
  assert.equal(read("lean/" + lib + ".lean").split("\n").filter(
    line => line === "import " + lib + "." + name).length, 1);
  assert.equal(sha256(text), digest, name);
  if (i !== 2) {
    const prefix = "#print axioms " + lib + "." + ns + ".";
    const declared = Array.from(text.matchAll(/^(?:def|theorem) (\S+)/gmu), m => prefix + m[1]);
    assert.deepEqual(audit.split("\n").filter(line => line.startsWith(prefix)).sort(), declared.sort());
  }
}

function imports(extra = "") {
  const direct = new Set();
  for (const [lib, count] of [["QICNLean", 113], ["QICNLeanV2", 25]]) {
    const dir = "lean/" + lib;
    const files = fs.readdirSync(path.join(FRAMEWORK, dir), { recursive: true })
      .filter(f => f.endsWith(".lean")).map(f => dir + "/" + f);
    files.push(dir + ".lean");
    assert.equal(files.length, count);
    for (const file of files) {
      const src = (read(file) + extra).replace(/\/-[\s\S]*?-\/|--[^\n]*/gu, "");
      for (const [, dep] of src.matchAll(/^\s*(?:(?:public|private|meta)\s+)*import\s+(?:all\s+)?(\S+)/gmu)) {
        if (dep.startsWith("Mathlib")) direct.add(dep);
        if (lib === "QICNLeanV2") assert.doesNotMatch(dep, /^QICNLean\b/u);
      }
    }
  }
  assert.equal(direct.size, 94);
  assert.equal(sha256([...direct].sort().join("\n")), "275abda62fb9403544bacfdd4d99011bcf3b6b722c45cd73082b6016a0cf47a2");
  return direct.size;
}

function coverage(data, md) {
  assert.equal(data.rows.length, 462);
  assert.deepEqual(data.counts, { EXACT_MATCH: 250, FINITE_OR_PARTIAL_KERNEL: 26,
    PENDING_MATHLIB: 170, EMPIRICAL_OR_PROTOCOL_BOUNDED: 16 });
  for (const [state, n] of Object.entries(data.counts)) {
    assert.equal(data.rows.filter(row => row.classification === state).length, n);
  }
  for (const [key, witness] of Object.entries(targets)) {
    const id = "bridge:" + key;
    const rows = data.rows.filter(r => r.registry_id === id);
    assert.equal(rows.length, 1);
    const [row] = rows;
    assert.equal(row.classification, "EXACT_MATCH");
    assert.deepEqual(row.remaining_obligations, []);
    assert.ok(row.lean_witnesses.some(w => w.module === "QICNLean.QICNSigma1Emergence" &&
      w.symbol === "QICNLean.Sigma1Emergence." + witness));
    assert.ok(sources[2].includes("theorem " + witness + " "));
    const line = md.split("\n").find(l => l.startsWith("| `" + id + "` |"));
    assert.ok(line?.includes("| EXACT_MATCH |") && line.includes("." + witness));
  }
}

function windowsCheckout() {
  withTemporaryDirectory("qicn-ab-", dir => {
    const git = args => execFileSync("git", args, { cwd: dir, stdio: "pipe" });
    git(["init", "--quiet"]);
    git(["config", "core.autocrlf", "true"]);
    const files = modules.map(([, name]) => name + ".lean");
    files.forEach((file, i) => fs.writeFileSync(path.join(dir, file), sources[i]));
    git(["add", "--", ...files]);
    git(["checkout-index", "--prefix=win/", "--", ...files]);
    files.forEach((file, i) => {
      const text = fs.readFileSync(path.join(dir, "win", file), "utf8");
      assert.ok(text.includes("\r\n"));
      validate(i, text);
    });
  });
}

function python(file, verdict) {
  const exe = process.env.QICN_LOTE_PYTHON || (process.platform === "win32" ? "python" : "python3");
  for (const guard of [false, true]) {
    const args = [...(guard ? ["-S"] : []), "-B", "scripts/paso4b/" + file];
    const out = spawnSync(exe, args, { cwd: FRAMEWORK, encoding: "utf8" });
    if (out.error) throw out.error;
    assert.equal(out.stderr, "");
    assert.equal(out.status, guard ? 2 : 0);
    if (guard) assert.equal(lf(out.stdout), "BLOCKED_PYTHON_ENV\n");
    else {
      const value = JSON.parse(out.stdout);
      assert.equal(value.verdict, verdict);
      for (const key of Object.keys(BOUNDARY)) assert.equal(value[key], false);
    }
  }
}

// Exercise the actual frozen evaluator, moving every raw observation by at most r.
function measure(t, r) {
  const box = (l, u) => ({ lower: [l], upper: [u] });
  const design = { horizon: 1, dimension: 1, independence: "independent_blocks",
    safe: box(0, 1), collapse: [box(1, 1)], nullSet: [box(0, 0)], maximumStep: 1,
    identityAlternatives: ["a"], perturbations: ["a"], rivals: ["a"], continuityTrials: ["a"],
    thresholds: Object.fromEntries(INVARIANT_IDS.map(id => [id, 0])), instrumentRadius: r,
    legibility: { cut: .5, quantizerCut: .5, noiseRadius: 1/16 } };
  const trace = x => [[x], [x]];
  const x = trace(.5+t), y = trace(.75-t), z = trace(.25-t);
  const block = {
    persistence: { a: trace(.25+t) },
    identity: { reference: x, matched: y, alternatives: { a: z } },
    continuity: { a: { states: [[.5-t], [.75+t]], identityPreserved: true, incompatible: false } },
    differentiation: { left: trace(.5-t), right: trace(.75+t) },
    integration: { observed: x, referencePrediction: y, rivalPredictions: { a: z } },
    legibility: [{ expected: 0, before: .25-t, target: [.75+t, .75+t], sham: [.25-t, .25-t] }]
  };
  return evaluateMeasurements({ blocks: ["a", "b"].map(id => ({ ...block, id })), design, alpha: .05 });
}

const r = 1/32, before = measure(0, r), after = measure(r, r);
assert.deepEqual(INVARIANT_IDS.map(id => Math.abs(after.estimates[id].estimate -
  before.estimates[id].estimate)/r), [1, 4, 2, 2, 4, 1]);
assert.deepEqual(INVARIANT_IDS.map(id => after.estimates[id].instrumentRadius/r), [1, 4, 2, 2, 4, 2]);
assert.equal(after.diagnostics[0].legibility.L1 - before.diagnostics[0].legibility.L1, 2*r);

sources.forEach((src, i) => validate(i, src));
const direct_mathlib = imports();
windowsCheckout();
const data = JSON.parse(read(matrix + ".json"));
const md = read(matrix + ".md");
coverage(data, md);
const mutations = [
  [0, "hatt : ∃", "hatt : ∀"], [0, "4 * L * e + ωε", "4 * L * e - ωε"],
  [0, "2, 4, 1]", "2, 4, 2]"], [1, "hLπ : 0 ≤ Lπ", "hLπ : True"],
  [1, "hP : P.Nonempty", "hP : True"], [2, "hβ1 : β < 1", "hβ1 : β ≤ 1"],
  [2, "Metric.ediam", "Metric.diam"], [2, "9 ≤ d", "8 ≤ d"],
  [2, "1/6561", "1/512"], [0, "by", "sorry"], [1, "by", "admit"],
  [1, "import QICNLeanV2.", "import QICNLean."]
];
for (const [i, a, b] of mutations) {
  assert.ok(sources[i].includes(a), a);
  assert.throws(() => validate(i, sources[i].replace(a, b)), assert.AssertionError);
}
assert.throws(() => imports("\nimport Mathlib.Unapproved\n"), assert.AssertionError);
for (const key of Object.keys(targets)) {
  const copy = structuredClone(data);
  copy.rows.find(row => row.registry_id === "bridge:" + key).lean_witnesses = [];
  assert.throws(() => coverage(copy, md), assert.AssertionError);
}
python("test_infimum_coverage.py", "INFIMUM_COVERAGE_PASS");
python("test_sigma1_emergence.py", "SIGMA1_EMERGENCE_PASS");
console.log(JSON.stringify({ policy_boundary: POLICY_BOUNDARY, verdict: "LOTE_AB_VALIDATION_SIGMA1_PASS", direct_mathlib,
  rejected: mutations.length + 1 + Object.keys(targets).length, crlf: true, ...BOUNDARY }));
