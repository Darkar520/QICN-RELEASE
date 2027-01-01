"use strict";

const POLICY_BOUNDARY = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { execFileSync, spawnSync } = require("node:child_process");
const { sha256, FRAMEWORK, BOUNDARY, withTemporaryDirectory } = require("./lib/phase1b-runtime.cjs");
const lf = text => text.replace(/\r\n/gu, "\n");
const read = file => lf(fs.readFileSync(path.join(FRAMEWORK, file), "utf8"));
// LF digests of the seven original modules and the common certificate bridge.
const modulesByName = {
  "QICNPaper4BaseCoreBridge": "bd3b28646abe3df6da5764abf064a7aa20c590e76171411c4d25bd2105160d86",
  "QICNPaper4Validation": "b874940b80eb8ecb8a0cad1e462fe5ca623f75a2e780d26e9e978892e0f80442",
  "QICNPaper4Concentration": "ebdbe3360a2705d9938d6aba1d1e7390292e4c9d4b7fa0d7278b12ef4861ab84",
  "QICNPaper10Adjudication": "acc37a6d215e6cfe76aef13df89ede3ef8e2ac569929957b29f2f66ef51ecb93",
  "QICNPaper10Leakage": "12bc3f99d96ca97e178ab8ce85ff389f050437059157cfc1e494a7828fd92516",
  "QICNPaper10Inference": "6cc5985c0bc43b670980d65c71d72ffebbc6f0d0eb47bf5fd41fb60a2fd10ac6",
  "QICNPaper10Certification": "9f328116f731402a37501aaa238ba433973ea2b4fdb0abce3c2404a109c46412",
  "QICNPaper10Density": "ccd687e667fb33e57c14174b4c329a76db4eb971c66caa308a6adf6dee376014"
};
const matrix = "docs/ai-platform-outputs/repair-plans/RUTA6_PAQUETE_LEAN_Y_MECANIZACION_2026-11-14/COVERAGE_MATRIX_419";
const witnesses = {
  "paper10:theorem:hash-anchored-non-alterability-l293": "frozen_record",
  "paper10:theorem:thm-null-forced": "Rule.clean_null Rule.coupling_null independent_seed forced_minimum",
  "paper10:proposition:alternative-detectability-criterion-l577": "detectability zero_margin_failure certification_union rectangle_certification projected_certification family_error",
  "paper10:theorem:thm-coverage-sensitive-leakage": "Rule.clean_null Rule.coupling_null Atom.realize_clean Atom.realize_coupled antitone_bound forced_minimum",
  "paper10:theorem:thm-independent-block-risk-intervals": "conditional_law multinomial endpoints_exist exact_failure zero_trials rectangle_failure joint_projection corners audit_domination iid_count_law audit_cap iid_rectangle_certification iid_projected_certification family_error",
  "paper10:proposition:prop-block-label-permutation": "single_orbit exchangeable_test coverage_fixed superuniform",
  "paper10:theorem:thm-stationary-ar1-likelihood-gls": "innovation_det precision_det precision_inverse precision_positive quadratic stationary_likelihood likelihood_ratio gls_unique stationary_ar1_gls_unique product_density transform_volume stationary_density",
  "paper4:proposition:evaluator-specificity-l185": "evaluator_specificity quarantine_counterexample",
  "paper4:proposition:integrity-first-inference-l229": "Bridge.authorize_iff Bridge.integrity_first_inference",
  "paper4:corollary:corollary-l273": "Bridge.Design.stays Bridge.Design.decision Bridge.Design.eligibility Bridge.Design.policy_off_blocks",
  "paper4:theorem:thm-campaign-block-sign-test": "trials_mono sign_domination iid_payoff sign_test power threshold_twenty shared_bit",
  "paper4:proposition:prop-campaign-pathology-inflation": "inflation independent_test_union test_union_bound strict_inflation",
  "paper4:theorem:thm-external-interface-falsation-bound": "bounded_mgf hoeffding_upper hoeffding_lower radius_tail calibrated_null calibrated_power sufficient_size falsation alternative_power",
  "paper4:proposition:prop-external-interface-nonidentifiability": "randomized_nonidentifiability seed_dependence seeded_rejection"
};
// Per row at a281c480c184, hash the JSON object with its original indentation and the Markdown line.
const exclusions = {
  "paper10:theorem:non-transitivity-of-internal-support-l217": [
    "54c7536aed7211ba54f6dd98e54aa7fe53253537133f8bf370b3fc3ab3a6064b",
    "462b67153e93fa650745b5e8a361ccc4f471ac36e9667a0995fabee66abd1984"
  ],
  "paper10:proposition:operational-closure-of-a-comparative-program-l240": [
    "ab9f3a46a60d367cb8841cf707f942abb156f7f5269b690f2a4b9e58aa2464c0",
    "35d8155cc13797dc79fd548b3cad86f43fbe7f86d6960fcdeddfc4631be7114b"
  ],
  "paper10:proposition:comparator-homologation-is-conditional-l447": [
    "5d8d0a69b299552b41ca6121f28272ad111741cd4eefc559f282e6d7ede1d8fe",
    "ef7eb798387276145876a582fea27dc1d109c9f11e171147501941ba22d27865"
  ],
  "paper10:proposition:prop-external-not-closure": [
    "2d821aa23d7d5fa963205c34361692c74bb0d93f8f08440b74c3bd0465af9cff",
    "552081db685985288b0a90a99f9f29e706d5a530a7ea2413a7489f1b774bb03d"
  ]
};
const bridged = new Set(["paper4:proposition:integrity-first-inference-l229", "paper4:corollary:corollary-l273"]);
const umbrella = read("lean/QICNLean.lean").split("\n");
const sources = Object.fromEntries(Object.keys(modulesByName).map(name => [name, read("lean/QICNLean/" + name + ".lean")]));
const js = read("scripts/lib/independent-block-inference.js");

function validate(name, text) {
  assert.doesNotMatch(text, /\b(?:sorry|sorryAx|admit|axiom|unsafe|native_decide)\b/u);
  assert.equal(umbrella.filter(line => line === "import QICNLean." + name).length, 1);
  assert.equal(sha256(lf(text)), modulesByName[name], name);
}

function directImports(text) {
  const code = text.replace(/\/-[\s\S]*?-\/|--[^\n]*/gu, "");
  return Array.from(code.matchAll(/^\s*(?:(?:public|private|meta)\s+)*import\s+(?:all\s+)?(Mathlib\S*)/gmu), m => m[1]);
}

function imports(extra = "") {
  const direct = new Set(directImports(extra));
  for (const [lib, count] of [["QICNLean", 113], ["QICNLeanV2", 21]]) {
    const dir = "lean/" + lib;
    const files = fs.readdirSync(path.join(FRAMEWORK, dir), { recursive: true })
      .filter(f => f.endsWith(".lean")).map(f => dir + "/" + f);
    files.push(dir + ".lean");
    assert.equal(files.length, count);
    for (const file of files) for (const dep of directImports(read(file))) direct.add(dep);
  }
  assert.equal(direct.size, 94);
  assert.equal(sha256([...direct].sort().join("\n")), "275abda62fb9403544bacfdd4d99011bcf3b6b722c45cd73082b6016a0cf47a2");
  const seven = new Set(Object.values(sources).flatMap(directImports));
  assert.equal(seven.size, 12);
  for (const dep of seven) assert.ok(direct.has(dep));
  return direct.size;
}

function coverage(raw, md) {
  const { rows, counts } = JSON.parse(raw);
  assert.equal(rows.length, 462);
  assert.deepEqual(counts, { EXACT_MATCH: 250, FINITE_OR_PARTIAL_KERNEL: 26,
    PENDING_MATHLIB: 170, EMPIRICAL_OR_PROTOCOL_BOUNDED: 16 });
  const lines = md.split("\n");
  function pair(id) {
    const matched = rows.filter(r => r.registry_id === id);
    const found = lines.filter(l => l.startsWith("| `" + id + "` |"));
    assert.equal(matched.length, 1, id);
    assert.equal(found.length, 1, id);
    return [matched[0], found[0]];
  }
  for (const [id, names] of Object.entries(witnesses)) {
    const [r, line] = pair(id);
    assert.equal(r.classification, "EXACT_MATCH");
    assert.equal(line.split(" | ")[2], "EXACT_MATCH");
    assert.deepEqual(r.remaining_obligations, []);
    if (bridged.has(id)) {
      assert.ok(r.lean_witnesses.every(w => w.module === "QICNLean.QICNPaper4BaseCoreBridge"));
    }
    if (id.endsWith("evaluator-specificity-l185")) {
      assert.ok(r.fidelity_notes.includes("exclusión del soporte de todos los artefactos inválidos enumerados, incluida cuarentena por semilla"));
    }
    assert.ok(line.includes(r.fidelity_notes));
    assert.deepEqual(r.lean_witnesses.map(w => w.symbol.split(".").slice(2).join(".")), names.split(" "));
    for (const w of r.lean_witnesses) {
      const moduleName = w.module.slice("QICNLean.".length);
      const ns = moduleName.startsWith("QICNPaper4") ? "Paper4" : "Paper10";
      assert.equal(w.module, "QICNLean." + moduleName);
      assert.ok(w.symbol.startsWith("QICNLean." + ns + ".") && line.includes(w.symbol));
      const symbol = w.symbol.split(".").at(-1);
      const definition = symbol === "escalate";
      assert.equal(w.kind, definition ? "definition" : undefined);
      assert.ok(sources[moduleName]?.includes((definition ? "def " : "theorem ") + symbol + " "), w.symbol);
    }
  }
  assert.equal(Object.keys(exclusions).length, 4);
  for (const [id, hashes] of Object.entries(exclusions)) {
    const [r, line] = pair(id);
    assert.equal(r.classification, "EMPIRICAL_OR_PROTOCOL_BOUNDED");
    const object = JSON.stringify(r, null, 2).replaceAll("\n", "\n    ");
    assert.ok(raw.includes(object));
    assert.deepEqual([sha256(object), sha256(line)], hashes, id);
  }
  for (const [state, count] of Object.entries(counts)) {
    assert.equal(rows.filter(r => r.classification === state).length, count);
  }
}

function windowsCheckout() {
  withTemporaryDirectory("qicn-papers-", dir => {
    const env = { ...process.env, GIT_CONFIG_COUNT: "1", GIT_CONFIG_KEY_0: "safe.directory", GIT_CONFIG_VALUE_0: "*" };
    const git = args => execFileSync("git", args, { cwd: dir, env, stdio: "pipe" });
    git(["init", "--quiet"]);
    git(["config", "core.autocrlf", "true"]);
    const files = Object.keys(sources).map(name => name + ".lean");
    for (const [name, text] of Object.entries(sources)) fs.writeFileSync(path.join(dir, name + ".lean"), text);
    git(["add", "--", ...files]);
    git(["checkout-index", "--prefix=win/", "--", ...files]);
    for (const file of files) {
      const text = fs.readFileSync(path.join(dir, "win", file), "utf8");
      assert.ok(text.includes("\r\n"));
      validate(path.basename(file, ".lean"), text);
    }
  });
}

function python() {
  const exe = process.env.QICN_LOTE_PYTHON || (process.platform === "win32" ? "python" : "python3");
  const run = args => spawnSync(exe, [...args, "-B", "scripts/paso4b/test_paper4_paper10_validation.py"],
    { cwd: FRAMEWORK, encoding: "utf8" });
  const guard = run(["-S"]);
  if (guard.error) throw guard.error;
  assert.equal(guard.status, 2);
  assert.equal(guard.stderr, "");
  assert.equal(lf(guard.stdout), "BLOCKED_PYTHON_ENV\n");
  const out = run([]);
  if (out.error) throw out.error;
  assert.equal(out.stderr, "");
  assert.equal(out.status, 0, out.stdout);
  const result = JSON.parse(out.stdout.trim().split("\n").at(-1));
  assert.deepEqual(result, { verdict: "PAPER4_PAPER10_PYTHON_PASS", synthetic_only: true,
    baseline_intervals: 560, expanded_intervals: 6432, inward_deviations: 0, ...BOUNDARY });
  return result;
}

const raw = read(matrix + ".json");
const md = read(matrix + ".md");
for (const [name, text] of Object.entries(sources)) validate(name, text);
const direct_mathlib = imports();
coverage(raw, md);
windowsCheckout();
const patched = text => assert.equal(sha256(text), "03d07c6a0c51fd86e018de8200f02755445b507c7abe484e388da191e1bfc001");
patched(js);
let rejected = 0;
function reject(check) {
  assert.throws(check, assert.AssertionError);
  rejected++;
}
reject(() => imports("import Mathlib.Unapproved\n"));
reject(() => patched(js.replace("total <=", "total >=")));
for (const [name, text] of Object.entries(sources)) {
  reject(() => validate(name, text.replace("theorem ", "theorem altered_")));
}
for (const token of ["sorry", "sorryAx", "admit", "axiom"]) {
  reject(() => validate("QICNPaper4Validation", sources.QICNPaper4Validation.replace("by", token)));
}
for (const id of Object.keys(witnesses)) {
  const data = JSON.parse(raw);
  const row = data.rows.find(r => r.registry_id === id);
  row.lean_witnesses.pop();
  reject(() => coverage(JSON.stringify(data, null, 2), md));
}
for (const id of bridged) {
  const data = JSON.parse(raw);
  const row = data.rows.find(r => r.registry_id === id);
  row.remaining_obligations = ["missing certificate"];
  reject(() => coverage(JSON.stringify(data, null, 2), md));
  row.remaining_obligations = [];
  row.classification = "FINITE_OR_PARTIAL_KERNEL";
  reject(() => coverage(JSON.stringify(data, null, 2), md));
}
for (const id of Object.keys(exclusions)) {
  const data = JSON.parse(raw);
  data.rows.find(r => r.registry_id === id).fidelity_notes += "!";
  reject(() => coverage(JSON.stringify(data, null, 2), md));
  reject(() => coverage(raw, md.replace(id + "` |", id + "` |!")));
}
const result = python();
console.log(JSON.stringify({ policy_boundary: POLICY_BOUNDARY, ...result, verdict: "PAPER4_PAPER10_VALIDATION_PASS",
  direct_mathlib, rejected, crlf: true, exclusions: 4 }));
