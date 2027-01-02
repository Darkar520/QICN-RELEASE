#!/usr/bin/env node
"use strict";

const POLICY_BOUNDARY = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false";

// external_support_certified=false, external_holdout_used=false, human_review_signed=false
const { loopDeclarations } = require("./lib/research-gate.cjs");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { createHash } = require("node:crypto");
const { FRAMEWORK, BOUNDARY } = require("./lib/phase1b-runtime.cjs");

const root = path.join(FRAMEWORK, "lean");
const read = file => fs.readFileSync(path.join(root, file), "utf8");
const lf = text => text.replace(/\r\n/gu, "\n");
const crlf = text => lf(text).replace(/\n/gu, "\r\n");
const code = text => lf(text).replace(/\/-[\s\S]*?-\/|--[^\n]*/gu, "");
const sha = text => createHash("sha256").update(text).digest("hex");
const stopSHA = "8c2194a3a7440a68c8733b5fe318499eda52cf8fdd1586a4f2ff1b74757d53f2";
const importsSHA = "275abda62fb9403544bacfdd4d99011bcf3b6b722c45cd73082b6016a0cf47a2";
const checkStop = text => assert.equal(sha(lf(text)), stopSHA);

function sourcesOf(lib) {
  const files = fs.readdirSync(path.join(root, lib), { recursive: true });
  return [read(lib + ".lean"), ...files.filter(file => file.endsWith(".lean"))
    .map(file => read(path.join(lib, file)))];
}

function checkImports(sources) {
  const direct = new Set();
  const pattern = /^\s*(?:(?:public|private|meta)\s+)*import\s+(?:all\s+)?(Mathlib[\w.]*)\b/gmu;
  for (const source of sources) {
    for (const [, name] of code(source).matchAll(pattern)) direct.add(name);
  }
  assert.equal(direct.size, 94);
  assert.equal(sha([...direct].sort().join("\n")), importsSHA);
}

function declarations(source) {
  const text = code(source);
  const ns = text.match(/^namespace (\S+)/mu)?.[1];
  const pattern = /^(?:noncomputable )?(?:theorem|def|abbrev|structure) (\S+)/gmu;
  return Array.from(text.matchAll(pattern), ([, name]) => {
    assert.ok(ns);
    assert.match(name, /^\w+$/u);
    return ns + "." + name;
  }).concat(loopDeclarations(ns, text));
}

const A = {
  "stopRollout": "6d3918f8578bf3734c9532408d629983cfa2d26972f79c3bf306172b33c9c569",
  "playOf": "081fd18396cee6068cb16e80373493751ed55cfaae497731104a19008cb57399",
  "stopRollout_abs_le": "b3b4a2865bd6aa13d46f118143d4b4f41da5801efbe25f8508d4168121e0283c",
  "stopRollout_mono": "f0e77d97f5859a506dd1b6f4727ea7ccb36fe90aada2baf2131cd60f52a35eca",
  "stopRollout_nonexpansive": "4f54ff53ddc763eb0daaf274205c7c33b823ca59358cccd613d68b3365b02f7c",
  "scalar_stop_single_step_wiping_out": "e187401729aa2a51db8834d538697bbcb7710d06c5f14fc4a19e1a02bc35b589",
  "scalar_stop_surviving_diameter_bound": "828ddfbe5dd631f983b7b5b46da6d13b1a32a15bdca2b69884fdb8c99d885bce",
  "scalar_stop_oscillation_wiping_out": "be12a3331ec22c326340e959c4c17c4c8372e3429974f0b40f0b471475a2e763",
  "scalar_stop_wiping_out_iff": "512cd87bf79341c2abe6acd0f86e481fa28f3cce16215c11331090228ce9ac82",
  "coupledRollout": "3282d4cc1b5164595ed3fb51997acbc41ad52c3beba3c586e73ff93397a10dac",
  "coupledBank_wiping_out_iff": "82dc5dcec087c4878383cc4bd01bb9e4894b5adb8be8083eaae0f3ca46ca380f",
  "graded_bank_selective_erasure_and_retention": "77152a00317628197e288b6787e1bdbe81f8d2d83b13ad93d510b60529b72f6b",
  "ballRollout": "b3e0a18adb90f42b9a63275703520fa6f4e9f8dad1b8f248c26fdf288d6aaaac",
  "ballRollout_norm_le": "dcee6e5023f885f2e222e2258c6bb40f7b2be7d5714b2b949d4f029ed44fb677",
  "ballProj_radial_strict_contraction": "d21861208970cb66e31f2e08b7300272f7c266affc79f64959cc7ac76cfa6fe0",
  "ballStop_exponential_synchronization": "f2155e980d15cb3cd526e63bd9dfce6ada996bfe2308ac9858152c683b3770c4",
  "ce_m4_2_ball_single_kick_non_erasure": "2bfc3a7d6681c0d50a43d66bc354ffc2ee5b8afb2fbe7d54dae7d9c2ced151c1",
  "ballStop_no_finite_time_wiping_out": "774474fdf19597d40d447f29da4d0c447ec7dbe04768dc1e5d539ab8efc7ab41",
  "mimo_incremental_energy_dissipation": "0b28351a42642488af5e34bfd6f4e6e06a32a1367b48c9b1fad2a42ad8943802",
  "mimo_two_step_relative_anti_nyquist": "45b0c3be52e46c6aaa5340c2bf6a6b8701b6c830490ec6d3c7fdbaca1787db29",
  "mimo_incremental_forgetting": "e16d6e8c4930655b812b1557696c448140d9aa8248d750780126b792952b622b",
  "mimo_incremental_forgetting_integrator": "6a0924c79a058c24d0161fee746209202f387f7c45afce1e96868c8876446c77",
  "closed_loop_asymptotic_synchronization": "9400cfa917285204c7428033f2dfaa204ed0747b4ba24d82dd005164b965869f",
  "ce_m4_3_stiction_blocks_unforced_sync": "ae6be3992964c95e1ee843cf967fb80d6c2fd18df9e5e0aa76d439d9ad1c7916"
};
const B = {
  "zeroMemoryLoading": "6e917edd91c675f082037d0f9a1dfca6059b22bfc883b6a6b8d6cc6b8d91d7ea",
  "canonicalWeight": "4c62ce306fe75a542da86a1171dad9e52f61ddf5a970a23659cfbeaa08afc75d",
  "reversal_recovers_zero_memory_loading": "d542cb6e4040a9a3ad0c9abe34af49961dd159016057bf141033b630c05c755a",
  "bank_reversal_recovers_loading": "438e3430b45c9ac5f7de90adca8d176da2ab4e95542cdac1f701de0c4875fa46",
  "canonicalWeight_neg_axis": "5fb48fd2d7301fc62a114060ebbd7b492929fb47ce0a76f69100f1321fbca093",
  "canonicalWeight_scaling_gauge_invariant": "9b69314f8e2b24698d6c796b6325d9922bac884801c6e651e11d790ccc990141",
  "canonicalWeight_orthogonal_equivariant": "ec013c97abb2aa14548835bc61f7b36f1e40f90a5dc59765c9b68a6d8ff0fddd",
  "exists_hyperplane_avoiding_point": "2e8e85863c11bf9daf582e6ca5a73dd559df31d16bbe3c05d173c1c146d2b047",
  "loading_second_difference_recovers_canonicalWeight": "8985589dfb2f36faa04fa5eef325dbd671481d9e2c51b2992f90a3107311b2f8",
  "coupledBank_global_identifiability_iff": "2657b1cf96624bd13c3c0bac5d50636954187098f4e7449ab602c6435cd678f5",
  "coupledBank_orthogonal_identifiability_iff": "50a3a527ea230b4589a1bdf8025ed94969aafacf71e9448944b4d7480d17aa79",
  "linear_spring_bank_decoupling_identifiability": "ad1ea5a6ce4f29aef858859caf138cd6b6a38b807437a5f736571b03d7a833fc",
  "axisYieldForce": "a7a8a3a58d21293f7dc0bbf54d8a656aa62ad9234f9d29bf0307f85f6d4ecc0e",
  "zonotope_support_second_difference_recovers_axisYieldForce": "248aec0ee5861b53c30de4da7b2e52c8f64d0af700dcf9a1b066c0b843445844",
  "bolker_zonotope_uniqueness_iff": "67588355ee7df9fa24b826e30507116360430040135973617932bf4933fcbd3b",
  "ce_m4_4_same_gram_and_zonotope_different_bank": "3653897743e65fc887d28bb7f1de8d20df10855f5cfdc048714f3b113fe2f02a",
  "ce_m4_6_invasiveness_identifiability_duality_witness": "6eca49b92eeaf5c6a3d3ff90fbe21b46a96b9ef5c134a87b1eea5c0685192903"
};

const banned = ["sorry", "sorryAx", "admit", "axiom", "unsafe", "implemented_by",
  "extern", "native_decide", "all_goals", "lemma"];

// SHA-256 over the complete public header with whitespace canonicalized.
function checkModule(source, ns, keys, count, theorems) {
  assert.ok(!source.includes("\r") || crlf(source) === source);
  const lines = lf(source).replace(/\n$/u, "").split("\n");
  assert.ok(lines.length < 1500);
  for (const line of lines) assert.ok([...line].length <= 100, line);
  assert.doesNotMatch(lf(source), /\r/u);
  assert.doesNotMatch(source, new RegExp("\\b(?:" + banned.join("|") + ")\\b", "u"));
  const text = code(source);
  assert.deepEqual(text.match(/^namespace \S+/gmu), ["namespace " + ns]);
  assert.deepEqual(text.match(/^set_option .+/gmu), ["set_option linter.style.header false in"]);
  const imports = text.split("\n").map(s => s.trim()).filter(s => /\bimport\b/u.test(s));
  assert.deepEqual(imports.filter(s => !/^import Mathlib\.[\w.]+$/u.test(s)),
    ["import QICNLeanV2.MultivariableStopPassivity"]);
  const names = declarations(source);
  assert.equal(names.length, count);
  assert.deepEqual(names, Object.keys(keys).map(name => ns + "." + name));
  assert.equal(text.match(/^theorem /gmu)?.length, theorems);
  const matches = [...text.matchAll(/^(theorem|def) (\w+)\b/gmu)];
  assert.equal(matches.length, count);
  for (const { index, 1: kind, 2: name } of matches) {
    const block = text.slice(index);
    const end = block.search(kind === "theorem" ? / := by$/mu : / :=|\n  \| 0 =>/u);
    assert.ok(end > 0, name);
    const signature = block.slice(0, end).trim().replace(/\s+/gu, " ");
    assert.equal(sha(signature), keys[name], name);
  }
}

const v2 = sourcesOf("QICNLeanV2");
const sources = [...sourcesOf("QICNLean"), ...v2];
const expected = v2.flatMap(declarations).sort();
const audit = read("AuditQICNLeanV2.lean");
const stop = read("QICNLeanV2/StopPassivity.lean");
function checkAudit(text) {
  const lines = code(text).split("\n").map(s => s.trim()).filter(s => s.startsWith("#print"));
  assert.deepEqual(lines.sort(), expected.map(name => "#print axioms " + name));
}
assert.equal(sources.length, 136);
assert.equal(expected.length, 650);
assert.equal(new Set(expected).size, 650);

const reject = fn => assert.throws(fn, assert.AssertionError);
for (const [name, keys, count, theorems, fragment] of [
  ["WipingOutAndSynchronization", A, 24, 20, "|stopRollout r m₀ x t| ≤ r"],
  ["GlobalIdentifiabilityAndZonotopes", B, 17, 14, "0 < τ →"]
]) {
  const ns = "QICNLeanV2." + name;
  const source = read("QICNLeanV2/" + name + ".lean");
  const check = text => checkModule(text, ns, keys, count, theorems);
  assert.equal(code(v2[0]).split("\n").filter(s => s === "import " + ns).length, 1);
  check(source);
  check(crlf(source));
  reject(() => check(source + "\nimport QICNLeanV2.StopPassivity"));
  reject(() => check(source.replace("\n", "\r")));
  const first = Object.keys(keys)[0];
  const line = "#print axioms " + ns + "." + first;
  reject(() => checkAudit(audit.replace(line, "")));
  reject(() => checkAudit(audit + "\n" + line));
  reject(() => check(source.replace("def " + first, "def replaced")));
  reject(() => check(source.replace("def " + first, "def Bad.name")));
  reject(() => check(source.replaceAll(fragment, keys === A ? "True" : "1 < τ →")));
  reject(() => check(source.replace(" : ℝ", " : ℕ")));
  const mutations = keys === A ? [
    ["+ D (dx (t + 1))) +", "+ D (dx (t + 1))) -"]
  ] : [
    ["stopStep r m₀ (-(2 * r))", "stopStep r m₀ (2 * r)"],
    ["+ stopStep r mNeg", "- stopStep r mNeg"],
    ["2 * r i ≤ |⟪c i, w⟫|", "2 * r i ≤ ⟪c i, w⟫"],
    ["coupledBankNext r m₀ c (-w)", "coupledBankNext r m₀ c w"],
    ["+ coupledBankPort I α c mRevNeg", "- coupledBankPort I α c mRevNeg"]
  ];
  for (const [from, to] of mutations) {
    assert.ok(source.includes(from), from);
    reject(() => check(source.replace(from, to)));
  }
  reject(() => check(source.replace("MultivariableStopPassivity", "StopPassivity")));
  for (const token of banned) reject(() => check(source + "\n-- " + token));
  reject(() => check(source + "\nlemma bad : True := trivial"));
  reject(() => check(source + "\n--" + "x".repeat(99)));
  reject(() => check(source.trimEnd() + "\n--".repeat(1500 - source.trimEnd().split("\n").length)));
}
for (const format of [lf, crlf]) {
  checkAudit(format(audit));
  checkStop(format(stop));
  checkImports(sources.map(format));
  assert.deepEqual(v2.map(format).flatMap(declarations).sort(), expected);
}
reject(() => checkStop(stop.replace("import ", "Import ")));
reject(() => checkStop(stop + "\n"));
reject(() => checkImports([...sources, "import Mathlib.Outside"]));
reject(() => checkImports(
  sources.map(s => s.replaceAll("Mathlib.Tactic.Abel", "Mathlib.Outside"))));
console.log(JSON.stringify({ policy_boundary: POLICY_BOUNDARY, verdict: "FASEM_LOTE4_M4_PASS", audited: expected.length,
  sources: sources.length, m4a: 24, m4b: 17, theorems: [20, 14], mathlib_imports: 94,
  ...BOUNDARY }));
