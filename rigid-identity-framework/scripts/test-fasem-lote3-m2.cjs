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
  fiber_probe_minimax_lower: "σ / 2 ≤ ε",
  fiber_quotient_coercivity_impossible: "¬ ∃ c : ℝ, 0 < c",
  near_fiber_lipschitz_probe_lower: "(σ - L * δ) / 2 ≤ ε",
  lipschitz_blowup_of_near_fiber: "(σ - 2 * ε) / δ ≤ L",
  coercivity_latent_fiber_bound: "dist x₁ x₂ ≤ 2 * ε / c",
  scalar_fiber_midpoint_attains: "∀ u, ∃ s ∈ S, (b - a) / 2 ≤ |s - u|",
  ce_m2_1_jung_rational_triangle_obstruction: "13 / 12 ≤ max ‖u - z₁‖",
  finite_budget_metric_packing_obstruction: "(small : m < n)",
  hilbert_l2_pythagorean_probe_decomposition: "‖u (y i) - g (y i)‖ ^ 2",
  hilbert_l2_bayes_probing_lower_bound: "‖F i - condExp S w y F (y i)‖ ^ 2 ≤",
  linear_probe_excess_over_bayes: "‖u (y i) - P (y i)‖ ^ 2",
  bayes_binary_classification_floor: "risk (fun b => decide (1 / 2 ≤ q b)) = floor",
  affine_probe_convex_hull_obstruction: "Δ / 2 ≤ max",
  whitebox_stop_energy_affine_probe_obstruction: "bankEnergy I α m / 2 ≤ max",
  linear_probe_superposition_sum_floor: "(N : ℝ) - (k : ℝ) ≤ ∑ j : Fin N",
  affine_probe_superposition_mse_floor: "1 - (k : ℝ) / N ≤",
  affine_probe_superposition_worst_case_floor: "Real.sqrt (1 - (k : ℝ) / N) ≤ ε",
  ce_m2_2_superposition_R2_R3_witness: "Real.sqrt (1 / 3) ≤ ε"
};
const B = {
  stop_signed_scaling_gauge: "lam * coupledStopStep r m c d",
  coupledBank_scaling_gauge_invariance: "plastic I a b u (S m) (S n) d = plastic I α",
  mimoTraj_scaling_gauge_invariance: "fun t i => lam i * m t i",
  isOrthogonalOp_norm_pres: "‖U z‖ = ‖z‖",
  ballStop_orthogonal_equivariant: "= U (ballStopStep r m d)",
  mimoTraj_orthogonal_gauge_invariance: "(U ∘ x) (U ∘ v) m (U ∘ f)",
  stop_splitting_exact_equivalence: "plastic (univ : Finset Unit)",
  mimoTraj_automorphism_memory_opacity: "mimoTraj I M K D α r c x v n f ∧",
  ce_m2_3_automorphism_opacity_witness: "n 0 ≠ m 0",
  homogeneous_underdetermined_has_nonzero_solution: "d ≠ 0 ∧ ∀ j, ∑ i, a j i * d i = 0",
  overcomplete_bank_nontrivial_kernel: "δ ≠ 0 ∧ coupledBankPort univ α c δ = 0",
  elastic_fiber_trajectory_invariance: "m t i - n t i = m 0 i - n₀ i",
  mimo_relative_displacement_bound_stiff: "‖x T - x 0‖ ≤ l2 f T / Real.sqrt (2 * κ * γD)",
  closed_loop_energy_opacity_stiff: "∀ T, l2 f T ≤ Real.sqrt (2 * κ * γD) * ρ",
  mimo_relative_displacement_bound_integrator: "‖x T - x 0‖ ≤ Real.sqrt T * l2 f T / γD",
  closed_loop_energy_opacity_integrator: "Real.sqrt T * l2 f T ≤ γD * ρ",
  sub_saturation_gram_degeneracy: "(p (t + 1)) ↔ mimoStep J M K D",
  softplus_sub_max_bounds: "max a 0 + Real.log 2",
  clamp_eq_max_sub_max: "clamp (-r) r v = max (v + r) 0 - max (v - r) 0 - r",
  softclip_stop_gap: "≤ τ * Real.log 2",
  softclip_abs_le: "|softclip τ r v| ≤ r",
  homotopy_step_error: "|u - v| + ((1 - a) * r + Pmax + τ * Real.log 2)",
  homotopy_trajectory_linear_bound: "|u T - v T| ≤ T * ((1 - a) * r + Pmax + τ * Real.log 2)",
  eb_zero_variance_floor: "7 * w * k / (3 * (n - 1)) ≤ radius V w n k",
  eb_sample_complexity_lower_bound: "2 * V * k / g ^ 2 + 7 * w * k / (3 * g) < n",
  homotopy_eb_uncertifiability: "|score (u T) - score (v T)| - radius V w n k ≤ 0",
  ce_m2_3_sharp_slack_breakage_witness: "q 0 (3 / 5 + ε) - q (2 / 5) (3 / 5 + ε) = ε",
  ce_m2_4_gram_degeneracy_N2_vs_N3_witness: "q 0 = 3 / 2 ∧ z 0 = 2 ∧ q 0 ≠ z 0",
  ce_m2_6_observational_vs_lesion_divergence: "q (univ.erase true) (1 / 2) d = 1 / 2",
  ce_m2_6_control_boundary_nonidentifiability: "stepClosed (x₀ + 1) ≠ trajOpen (x₀ + 1) 1"
};

function checkModule(source, ns, keys, count, theorems) {
  const lines = lf(source).replace(/\n$/u, "").split("\n");
  assert.ok(lines.length < 1500);
  for (const line of lines) assert.ok([...line].length <= 100, line);
  assert.doesNotMatch(source, /\b(?:sorry|sorryAx|admit|axiom|all_goals|lemma)\b/u);
  const text = code(source);
  assert.deepEqual(text.match(/^namespace \S+/gmu), ["namespace " + ns]);
  assert.deepEqual(text.match(/^set_option .+/gmu), ["set_option linter.style.header false in"]);
  const local = ["import QICNLeanV2.MultivariableStopPassivity"];
  if (keys === B) local.push("import QICNLeanV2.EmpiricalBernstein");
  assert.deepEqual(text.match(/^import (?!Mathlib\.)\S+/gmu), local);
  const names = declarations(source);
  assert.equal(names.length, count);
  const pattern = /^theorem (\w+)\b([\s\S]*?) :=(?: by)?$/gmu;
  const signatures = new Map(Array.from(text.matchAll(pattern),
    ([, name, type]) => [name, type.replace(/\s+/gu, " ")]));
  assert.equal(signatures.size, theorems);
  assert.equal(Object.keys(keys).length, theorems);
  for (const [name, fragment] of Object.entries(keys)) {
    assert.ok(signatures.get(name)?.includes(fragment), name);
  }
  if (keys === B) {
    assert.doesNotMatch(signatures.get("homotopy_trajectory_linear_bound"), /∀ t, \|u t\|/u);
  }
}

const v2 = sourcesOf("QICNLeanV2");
const sources = [...sourcesOf("QICNLean"), ...v2];
const expected = v2.flatMap(declarations).sort();
const audit = read("AuditQICNLeanV2.lean");
const stop = read("QICNLeanV2/StopPassivity.lean");
const checkAudit = text => assert.deepEqual(
  Array.from(code(text).matchAll(/^#print axioms (\S+)/gmu), m => m[1]).sort(), expected);
assert.equal(sources.length, 138);
assert.equal(expected.length, 700);
assert.equal(new Set(expected).size, 700);

const reject = fn => assert.throws(fn, assert.AssertionError);
for (const [name, keys, count, theorems] of [
  ["ProbingObstructions", A, 24, 18],
  ["PassiveOpacityAndHomotopy", B, 34, 30]
]) {
  const ns = "QICNLeanV2." + name;
  const source = read("QICNLeanV2/" + name + ".lean");
  const check = text => checkModule(text, ns, keys, count, theorems);
  assert.equal(code(v2[0]).split("\n").filter(s => s === "import " + ns).length, 1);
  check(source);
  check(crlf(source));
  const [first, fragment] = Object.entries(keys)[0];
  const line = "#print axioms " + ns + "." + first;
  reject(() => checkAudit(audit.replace(line, "")));
  reject(() => checkAudit(audit + "\n" + line));
  reject(() => check(source.replace("theorem " + first, "theorem replaced")));
  reject(() => check(source.replace("theorem " + first, "theorem Bad.name")));
  reject(() => check(source.replace(fragment, "True")));
  const weakened = keys === A ? source.replace("13 / 12 ≤ max", "1 ≤ max")
    : source.replace("Real.sqrt (2 * κ * γD)", "Real.sqrt (1 * κ * γD)");
  reject(() => check(weakened));
  for (const token of ["sorry", "sorryAx", "admit", "axiom", "all_goals"]) {
    reject(() => check(source + "\n-- " + token));
  }
  reject(() => check(source + "\nlemma bad : True := trivial"));
  reject(() => check(source + "\n--" + "x".repeat(99)));
  reject(() => check(source + "\n--\n".repeat(800)));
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
console.log(JSON.stringify({ policy_boundary: POLICY_BOUNDARY, verdict: "FASEM_LOTE3_M2_PASS", audited: expected.length,
  sources: sources.length, m2a: 24, m2b: 34, theorems: [18, 30], mathlib_imports: 94,
  ...BOUNDARY }));
