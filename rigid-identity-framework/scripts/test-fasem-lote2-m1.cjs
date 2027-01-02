#!/usr/bin/env node
"use strict";

const POLICY_BOUNDARY = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false";

const { loopDeclarations } = require("./lib/research-gate.cjs");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { createHash } = require("node:crypto");
const { FRAMEWORK, BOUNDARY } = require("./lib/phase1b-runtime.cjs");

const lean = path.join(FRAMEWORK, "lean");
const moduleName = "QICNLeanV2.MultivariableStopPassivity";
const stopSHA = "8c2194a3a7440a68c8733b5fe318499eda52cf8fdd1586a4f2ff1b74757d53f2";
// SHA-256 of the sorted direct import set at da5c8a1, LF between entries.
const importsSHA = "275abda62fb9403544bacfdd4d99011bcf3b6b722c45cd73082b6016a0cf47a2";
const sha = text => createHash("sha256").update(text).digest("hex");
const read = file => fs.readFileSync(path.join(lean, file), "utf8");
const code = text => text.replace(/\/-[\s\S]*?-\/|--[^\n]*/gu, "");
const files = lib => [lib + ".lean", ...fs.readdirSync(path.join(lean, lib), { recursive: true })
  .filter(file => file.endsWith(".lean")).map(file => path.join(lib, file))];

function checkImports(sources) {
  const direct = new Set();
  for (const source of sources) {
    const imports = /^\s*(?:(?:public|private|meta)\s+)*import\s+(?:all\s+)?(Mathlib(?:\.\w+)*)\b/gmu;
    for (const match of code(source).matchAll(imports)) direct.add(match[1]);
  }
  assert.equal(direct.size, 94);
  assert.equal(sha([...direct].sort().join("\n")), importsSHA);
}

function declarations(source) {
  assert.doesNotMatch(source, /\b(?:sorry|admit|axiom)\b/u);
  const cleaned = code(source);
  assert.doesNotMatch(cleaned, /^\s*(?:@\[[^\]]*\]\s*)?(?:public\s+)?(?:noncomputable\s+)?lemma\b/mu);
  const ns = cleaned.match(/^namespace (\S+)/mu)?.[1];
  const names = [];
  for (const [, name] of cleaned.matchAll(/^(?:noncomputable )?(?:theorem|def|abbrev|structure) (\S+)/gmu)) {
    assert.match(name, /^\w+$/u);
    assert.ok(ns);
    names.push(ns + "." + name);
  }
  return names.concat(loopDeclarations(ns, cleaned));
}

function checkSignatures(source) {
  const text = code(source);
  const proofs = new Map();
  for (const match of text.matchAll(/^theorem (\w+)\b([\s\S]*?) :=(?: by)?\r?$/gmu)) {
    proofs.set(match[1], match[2].replace(/\s+/gu, " "));
  }
  assert.equal(proofs.size, 57);
  const key = {
    scalar_stop_exact_dissipation: "storage (s - m) + r *",
    coupledBank_exact_dissipation: "bankEnergy I α (s - m) + plastic",
    coupledBank_incremental_storage: "bankEnergy",
    convexStop_incremental_storage: "vecConvexProj",
    ballProj_nonexpansive: "≤ ‖x - y‖",
    ballStop_exact_dissipation: "r * ‖m + d - s‖",
    ballBank_exact_dissipation: "ballBankEnergy",
    ballBank_incremental_storage: "ballBankEnergy",
    mimo_coupled_exact_balance: "totalEnergy",
    mimo_coupled_incremental_passivity: "mimoStep",
    mimo_l2_displacement_bound: "l2 (delta x) T ≤ (1 / a) * l2 f T",
    mimo_l2_gain_sharp: "‖d‖ = 1 / a * ‖f‖",
    monotone_lipschitz_contracting: "ContractingWith (stepRate μ L η)",
    monotone_lipschitz_exists_unique: "∃! d, F d = b",
    mimoPort_exists_unique: "∃! d, mimoPortEq",
    ballPort_exists_unique: "∃! d",
    mimoPort_joint_stability: "‖b - b₂‖",
    mimoPort_root_is_unique_huber_minimizer: "μ / 2 * ‖w - d‖ ^ 2",
    weak_duality_boxQP: "boxQPDual",
    strong_duality_boxQP: "boxQPDual I A α c m b u = 0",
    pdas_fixed_point_is_exact_solution: "mimoPortEq I A α r c m d = b",
    mimo_small_gain_weight_linear: "< 4 * (1 - ρ)",
    mimo_gain_separation: "B < phaseBlindLower",
    zonotope_stiction_iff: "f ∈ zonotope",
    mimo_two_step_anti_nyquist_identity: "(4 : ℝ) • M v₁",
    psd_symm_op_cauchy_schwarz: "‖D u‖ ^ 2 ≤ ‖D‖ *",
    mimo_play_total_variation_bound: "/ (α i * r i)",
    mimo_unforced_converge_full_rank: "∀ i ∈ active I α r, ∃ b, Tendsto",
    ce_m1_1_port_sign_failure_R2: "b 1 < 0 ∧ 0 < d 1",
    ce_m1_2_noncollocated_energy_growth: "(5 : ℝ) / 2 < 29 / 4",
    ce_m1_3_singular_psd: "LowerBound (0 : Op Plane) 0",
    ce_m1_3_indefinite_three_roots: "IsSymmetricOp reflectionX",
    ce_m1_3_negative_weight_R2: "singlePort Id (-2)",
    ce_m1_4_hypercube_vs_ball_sqrt_k: "Real.sqrt k",
    ce_m1_4_bouc_wen_dissipation_identities: "boucWenRate",
    ce_m1_4_bouc_wen_regime_witnesses: "800 (-1100)",
    ce_m1_t6_rank_deficient_free_drift: "∀ B : ℝ, ∃ t, B < ‖x t‖"
  };
  for (const [name, fragment] of Object.entries(key)) assert.ok(proofs.get(name)?.includes(fragment), name);
  assert.doesNotMatch(proofs.get("mimoPort_exists_unique"), /IsSymmetricOp/u);
}

const v2 = files("QICNLeanV2").map(read);
const expected = v2.flatMap(declarations).sort();
const m1 = read("QICNLeanV2/MultivariableStopPassivity.lean");
const audit = read("AuditQICNLeanV2.lean");
const checkAudit = text => assert.deepEqual(
  Array.from(code(text).matchAll(/^#print axioms (\S+)/gmu), match => match[1]).sort(), expected);
const checkStop = text => assert.equal(sha(text.replace(/\r\n/gu, "\n")), stopSHA);
const stop = read("QICNLeanV2/StopPassivity.lean");
const sources = [...files("QICNLean").map(read), ...v2];
assert.equal(sources.length, 136);
assert.equal(expected.length, 650);
assert.equal(new Set(expected).size, expected.length);
assert.equal(expected.filter(name => name.startsWith(moduleName + ".")).length, 96);
assert.ok(code(read("QICNLeanV2.lean")).split(/\r?\n/u).includes("import " + moduleName));
checkAudit(audit);
checkSignatures(m1);
checkStop(stop);
checkImports(sources);

const crlf = text => text.replace(/\r?\n/gu, "\r\n");
checkStop(crlf(stop));
assert.deepEqual(v2.map(crlf).flatMap(declarations).sort(), expected);
checkSignatures(crlf(m1));
checkImports(sources.map(crlf));

const line = "#print axioms " + moduleName + ".strong_duality_boxQP";
const reject = fn => assert.throws(fn, assert.AssertionError);
reject(() => checkAudit(audit.replace(line, "")));
reject(() => checkAudit(audit + "\n" + line));
reject(() => checkSignatures(m1.replace("theorem strong_duality_boxQP", "theorem replaced")));
reject(() => checkSignatures(m1.replace("B < phaseBlindLower", "B ≤ phaseBlindLower")));
for (const token of ["axiom", "sorry", "admit"]) reject(() => declarations(m1 + "\n-- " + token));
reject(() => declarations(m1 + "\nlemma forbidden : True := trivial"));
reject(() => checkStop(stop + "\n"));
reject(() => checkStop(stop.replace("import ", "Import ")));
reject(() => checkImports([...sources, "import Mathlib.Outside"]));
reject(() => checkImports(sources.map(s => s.replaceAll("Mathlib.Tactic.Abel", "Mathlib.Outside"))));
console.log(JSON.stringify({ policy_boundary: POLICY_BOUNDARY, verdict: "FASEM_LOTE2_M1_PASS", audited: expected.length,
  m1: 96, theorems: 57, direct_mathlib: 94, stop_sha256: stopSHA, ...BOUNDARY }));
