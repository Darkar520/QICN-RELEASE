#!/usr/bin/env node
"use strict";

const POLICY_BOUNDARY = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false";

const assert = require("node:assert/strict");
const { execFileSync } = require("node:child_process");
const fs = require("node:fs");
const path = require("node:path");
const { FRAMEWORK, REPO, BOUNDARY, sha256, readJson, withTemporaryDirectory } = require("./lib/phase1b-runtime.cjs");
const { evaluate, INVENTORY, V2_INDICES } = require("./verify-conservation-postmerge.cjs");
const pins = require("./lib/phase1b-conservation-pins.json");

const matrix = "docs/ai-platform-outputs/repair-plans/RUTA6_PAQUETE_LEAN_Y_MECANIZACION_2026-11-14/COVERAGE_MATRIX_419";
const modules = [
  ["QICNP0A1DiscreteBridgeAndCoupled", "QICNLean.P0A.DiscreteBridge"],
  ["QICNP0A2IrreducibleObservationAndBridgeIdentity", "QICNLean.P0A.FoundationsAndBridge"],
  ["QICNP0B1WeightedHistoryAndTopology", "QICNLean.P0B.WeightedHistoryAndTopology"],
  ["QICNP0B2CircleTowersTernaryAndHilbertDissipation", "QICNLean.P0B.CircleTowersAndHilbertDissipation"],
  ["QICNP0B3WedgeMetricSectorAndResistanceFamily", "QICNLean.P0B.WedgeAndSectorResistance"]
];
// Pin the witnesses independently of both generated views of the matrix.
const targets = [
  ["basecore:lemma:lem-two-factor-label-obstruction", 0, [
    "lem_two_factor_label_obstruction"
  ]],
  ["basecore:lemma:lem-directed-resonance-bound", 0, [
    "lem_directed_resonance_bound", "schur_test_discNorm"
  ]],
  ["basecore:theorem:thm-discrete-contraction", 0, [
    "thm_discrete_contraction", "discCube_dist_eq"
  ]],
  ["basecore:theorem:thm-bridge", 0, [
    "thm_bridge_orbit_bound", "thm_bridge_uniform_convergence"
  ]],
  ["basecore:corollary:cor-bridge-fixed-points", 0, [
    "cor_bridge_fixed_points", "cor_bridge_fixed_points_tendsto"
  ]],
  ["basecore:theorem:thm-realized-nonconstant-bridge", 0, [
    "thm_realized_nonconstant_bridge", "lem_cell_average_error"
  ]],
  ["basecore:proposition:prop-coupled-energy-phase-bridge", 0, [
    "prop_coupled_energy_phase_bridge", "coupled_rational_sector_constants", "coupled_one_step",
    "frozen_row_quadrature", "coupled_response_estimate", "coupled_clamp_estimate",
    "coupled_equilibrium_gap"
  ]],
  ["basecore:theorem:thm-basecore-irreducible-observation", 1, [
    "thm_basecore_irreducible_observation", "universal_observability_implies_charpoly_irreducible",
    "repSymbol_sep"
  ]],
  ["paper1:lemma:lem-bridge-identity", 1, [
    "lem_bridge_identity_channel_unique", "lem_bridge_identity_prefix_reconstruction",
    "lem_bridge_identity_prefix_tendsto", "lem_bridge_identity_contraction_attraction",
    "lem_bridge_identity_disjoint_channel_control"
  ]],
  ["basecore:proposition:prop-weighted-history", 2, [
    "full_product_finite_iff_bounded_tail", "finite_diam_bounded_tail_iff_global",
    "inverse_limit_finite_iff_subset_sector", "weighted_sup_real_prefix_tail_diff",
    "coherentCarrier_isCompact", "prop_weighted_history_surjective_lift",
    "prop_weighted_history_nonvanishing_tail_control"
  ]],
  ["basecore:corollary:conditional-isomorphism-requires-extra-structure-l148", 2, [
    "hausdorff_exact_quarter_without_homeomorphism", "prop_coherent_history_transport"
  ]],
  ["basecore:proposition:prop-coherent-history-transport", 2, [
    "prop_coherent_history_transport", "coherentTransport_displacement_le"
  ]],
  ["paper1:theorem:thm-noalt", 2, [
    "thm_noalt_bijection", "thm_noalt", "projectiveHistories_t2Space"
  ]],
  ["paper1:theorem:thm-collapse", 2, [
    "restricted_bond_bijective", "thm_collapse", "unrestricted_binary_does_not_collapse"
  ]],
  ["paper1:theorem:thm-aleph-unique", 2, [
    "thm_aleph_exists_minimizer", "thm_aleph_unique_of_strictlyConvex", "weightedSumDist_continuous",
    "aleph_nonunique_convex_tie_control"
  ]],
  ["paper1:proposition:spectral-decay-condition-l1451", 2, [
    "prop_spectral_decay_condition", "summable_rpow_neg_of_gt_one", "harmonic_dyadic_block_ge_half",
    "not_summable_harmonic"
  ]],
  ["basecore:theorem:thm-projective-dissipation", 3, [
    "thm_projective_dissipation", "dissStageMap_commutes_bond", "dissStageMap_commutes_transport",
    "ternary_tail_exact", "ternary_E2_nonfactorization"
  ]],
  ["basecore:theorem:thm-ternary-regime-realization", 3, [
    "thm_ternary_regime_realization", "ternary_tail_exact", "ternary_E1_increment",
    "ternary_E2_nonfactorization"
  ]],
  ["basecore:theorem:thm-joint-transport-readout", 3, [
    "thm_joint_transport_readout", "joint_readout_biLipschitz", "joint_hausdorff_exact",
    "ternary_tail_exact"
  ]],
  ["basecore:theorem:thm-hilbert-projective-dissipation", 3, [
    "thm_hilbert_projective_dissipation", "hilbShiftOp_norm_le", "binCellAvg_sq_le",
    "anglePair_l2_bounds", "hilbert_eq_dist_constants_ge", "truncTailProj_commutes_hilbDissOp",
    "hilbert_finite_orbit", "hilbert_sharp_truncation"
  ]],
  ["basecore:proposition:prop-base-wedge-metric-sector", 4, [
    "prop_base_wedge_metric_sector", "wedge_cartesian_gap", "wedge_bilipschitz_gap",
    "hilbertWedge_eps_chain", "wedge_chain_cannot_switch_arms"
  ]],
  ["paper1:proposition:relation-to-rigidity-l471", 4, [
    "prop_relation_to_rigidity", "sectorMass_lt_top_iff"
  ]],
  ["paper1:theorem:thm-lml", 4, [
    "thm_lml", "latentStep_lipschitz_half", "latentRollout_independent_of_input"
  ]],
  ["paper1:theorem:thm-detectability", 4, [
    "thm_detectability", "thm_detectability_exhaustion"
  ]],
  ["paper1:corollary:cor-spectral-derivation", 4, [
    "cor_spectral_derivation_noise", "cor_spectral_derivation_linear", "sq_unitInterval_modulus_eq"
  ]],
  ["paper1:proposition:minimal-ccr-is-non-degenerate-and-rigid-l1301", 4, [
    "prop_minimal_ccr_non_degenerate_and_rigid", "minimalCCRBond_surjective", "bitFlipStage_comm"
  ]],
  ["paper1:theorem:thm-non-simulability", 4, [
    "thm_non_simulability", "sectorMass_lt_top_iff"
  ]],
  ["paper1:theorem:thm-non-transferability", 4, [
    "thm_non_transferability", "hausdorffEDist_biLipschitz", "infEDist_image_biLipschitz"
  ]],
  ["paper1:proposition:causal-interventional-invariance-l1489", 4, [
    "prop_causal_interventional_invariance"
  ]],
];
const counts = {
  EXACT_MATCH: 250, FINITE_OR_PARTIAL_KERNEL: 26, PENDING_MATHLIB: 170, EMPIRICAL_OR_PROTOCOL_BOUNDED: 16
};
const stopSHA = "8c2194a3a7440a68c8733b5fe318499eda52cf8fdd1586a4f2ff1b74757d53f2";
const importsSHA = "275abda62fb9403544bacfdd4d99011bcf3b6b722c45cd73082b6016a0cf47a2";
const forbidden = ["sorry", "sorryAx", "admit", "axiom", "unsafe", "implemented_by", "extern",
  "native_decide", "all_goals", "lemma", "partial", "_root_.sorryAx"];
const read = file => fs.readFileSync(file, "utf8");
const source = (root, name) => path.join(root, "lean", "QICNLean", name + ".lean");

function code(text) {
  // Preserve line starts. Nested comments must not introduce apparent witnesses.
  let depth = 0;
  let result = "";
  for (let i = 0; i < text.length; i++) {
    if (text.startsWith("/-", i)) {
      depth++;
      i++;
    } else if (depth && text.startsWith("-/", i)) {
      depth--;
      i++;
      if (!depth) result += " ";
    } else if (!depth && text.startsWith("--", i)) {
      i = text.indexOf("\n", i);
      if (i < 0) break;
      result += "\n";
    } else if (!depth || text[i] === "\n") result += text[i];
  }
  assert.equal(depth, 0);
  return result;
}

function checkModule(text, ns) {
  assert.ok(text.endsWith("\n") && !text.includes("\r"));
  assert.ok(!text.includes("Blueprint"));
  const lines = text.split("\n");
  assert.ok(lines.length - 1 < 1500 && lines.every(line => [...line].length <= 100));
  for (const token of forbidden) {
    assert.doesNotMatch(text, new RegExp("\\b" + token.replace(".", "\\.") + "\\b", "u"));
  }
  const header = text.match(/MIT license\.\nset_option linter\.style\.header false in\n\/-!([\s\S]*?)-\//u);
  assert.ok(header && header[1].includes("Copyright (c) 2026 QICN-FRAMEWORK"));
  for (const key of Object.keys(BOUNDARY)) assert.ok(header[1].includes(key + "=false"));
  const body = code(text);
  assert.equal(body.match(/linter\.style\.header/gu)?.length, 1);
  assert.deepEqual([...body.matchAll(/^\s*namespace\s+(\S+)/gmu)].map(m => m[1]), [ns]);
  const names = /^(?:[ \t]*@\[[^\n]*?\]\s*)?\s*(?:(?:public|protected|noncomputable)\s+)*(?:theorem|def|structure|class|abbrev|inductive|instance|opaque)\s+(\S+)/gmu;
  for (const [, name] of body.matchAll(names)) assert.ok(!name.includes("."), name);
  const proofs = [...body.matchAll(/^theorem (\S+)/gmu)].map(m => m[1]);
  assert.equal(new Set(proofs).size, proofs.length);
  return new Set(proofs);
}

function checkImports(root) {
  let total = 0;
  const direct = new Set();
  for (const [lib, count] of [["QICNLean", 113], ["QICNLeanV2", 19]]) {
    const dir = path.join(root, "lean", lib);
    const files = fs.readdirSync(dir, { recursive: true }).filter(f => f.endsWith(".lean"));
    const sources = [read(dir + ".lean"), ...files.map(f => read(path.join(dir, f)))];
    assert.equal(sources.length, count);
    total += sources.length;
    for (const text of sources) {
      const pattern = /^\s*(?:(?:public|private|meta)\s+)*import\s+(?:all\s+)?(Mathlib[\w.]*)\b/gmu;
      for (const [, name] of code(text).matchAll(pattern)) direct.add(name);
    }
  }
  assert.equal(direct.size, 94);
  assert.equal(sha256([...direct].sort().join("\n")), importsSHA);
  const stop = read(path.join(root, "lean/QICNLeanV2/StopPassivity.lean"));
  assert.equal(sha256(stop.replace(/\r\n/gu, "\n")), stopSHA);
  return total;
}

// Normalize only a Windows checkout. A versioned CR must fail even there.
function windowsText(text, blob) {
  if (blob) assert.ok(!blob.includes(13), "Versioned Lean source contains CR");
  return text.replace(/\r\n/gu, "\n");
}

function moduleText(root, name) {
  const raw = read(source(root, name));
  if (root !== FRAMEWORK || process.platform !== "win32") return raw;
  const ref = "HEAD:rigid-identity-framework/lean/QICNLean/" + name + ".lean";
  const blob = fs.existsSync(path.join(REPO, ".git"))
    ? execFileSync("git", ["cat-file", "blob", ref], { cwd: REPO }) : null;
  return windowsText(raw, blob);
}

function coverage(root, suite) {
  const { modules, targets, targetCount } = suite;
  const data = readJson(path.join(root, matrix + ".json"));
  const md = read(path.join(root, matrix + ".md")).split(/\r?\n/u);
  const rows = new Map(data.rows.map(row => [row.registry_id, row]));
  assert.equal(data.target_count, 462);
  assert.equal(data.rows.length, 462);
  assert.equal(rows.size, 462);
  const p0 = data.rows.filter(row => row.priority === 0);
  assert.equal(p0.length, 103);
  assert.ok(p0.every(row => row.classification === "EXACT_MATCH"));
  assert.equal(modules.length, suite.moduleCount);
  assert.deepEqual(data.counts, counts);
  for (const [key, value] of Object.entries(counts)) {
    assert.equal(data.rows.filter(row => row.classification === key).length, value);
    assert.ok(md[4].includes(key + ": " + value));
  }
  const umbrella = code(read(path.join(root, "lean/QICNLean.lean"))).split(/\r?\n/u);
  const proofs = modules.map(([name, ns]) => {
    assert.equal(umbrella.filter(line => line === "import QICNLean." + name).length, 1);
    return checkModule(moduleText(root, name), ns);
  });
  assert.equal(new Set(targets.map(([id]) => id)).size, targetCount);
  assert.equal(targets.length, targetCount);
  for (const [id, index, names] of targets) {
    assert.ok(names.length > 0, id);
    const [file, ns] = modules[index];
    const row = rows.get(id);
    assert.equal(row?.classification, "EXACT_MATCH", id);
    assert.deepEqual(row.remaining_obligations, []);
    assert.ok(["analytic_or_logical_theorem", "GENERAL_ANALYTIC_EXPLICIT_SCOPE"].includes(row.kernel_kind));
    const priority = id === "basecore:theorem:thm-basecore-irreducible-observation" ? 1 : suite.priority;
    assert.equal(row.priority, priority);
    const expected = names.map(name => {
      assert.ok(proofs[index].has(name), name);
      return { module: "QICNLean." + file, symbol: ns + "." + name };
    });
    assert.deepEqual(row.lean_witnesses, expected, id);
    const lines = md.filter(line => line.startsWith("| `" + id + "` |"));
    assert.equal(lines.length, 1, id);
    const symbols = expected.map(w => w.symbol).join(", ");
    assert.ok(row.fidelity_notes.trim() && lines[0].endsWith(
      " | EXACT_MATCH | P" + row.priority + " | " + symbols + " — " + row.fidelity_notes + " |"), id);
  }
  if (suite.checkScope) suite.checkScope(data.rows, md);
  return proofs.reduce((total, group) => total + group.size, 0);
}

function controls(temp, suite) {
  const { modules, targets } = suite;
  const root = path.join(temp, "rigid-identity-framework");
  for (const file of [INVENTORY, ...V2_INDICES, ...Object.keys(readJson(path.join(REPO, INVENTORY)).files)]) {
    if (file.includes("/monolithic/build/sections/")) continue;
    fs.mkdirSync(path.dirname(path.join(temp, file)), { recursive: true });
    fs.copyFileSync(path.join(REPO, file), path.join(temp, file));
  }
  assert.equal(pins.paper4_paper10_revision, "256de5ad7aeab5f75c2934b13ed68e52d81972ad");
  assert.equal(pins.schema, "qicn.phase1b.conservation-pins.v11");
  assert.equal(pins.lote_ab_revision, "a281c480c184c0e03512e1eecd29ab8f9ddec3ac");
  assert.equal(pins.p1_paper1_basecore_revision, "2552a8cab82ed63f2c6330b440082add591f85bd");
  assert.equal(pins.p0cd_revision, "2769f0f07b7279425512421032f417e0b26dcbf2");
  const clean = evaluate(temp, true);
  assert.equal(clean.verdict, "POSTMERGE_CONSERVATION_PASS");
  assert.equal(clean.authorized_p0ab_upgrades.length, 3);
  assert.equal(clean.authorized_p0cd_upgrades.length, 3);
  assert.equal(clean.authorized_p1_paper1_basecore_upgrades.length, 3);
  for (const { path: file, status, ...pin } of clean.authorized_p0ab_upgrades) {
    assert.deepEqual(pin, pins.authorized_p0ab_upgrades[file]);
    assert.equal(pin.approved_git_sha256, pins.authorized_p0cd_upgrades[file].previous_git_sha256);
  }
  let rejected = 0;
  function mutate(file, change, verify) {
    const original = fs.readFileSync(file);
    const altered = change(Buffer.from(original));
    assert.notDeepEqual(original, altered);
    fs.writeFileSync(file, altered);
    try {
      verify();
      rejected++;
    } finally {
      fs.writeFileSync(file, original);
    }
  }
  for (const { path: file, status, ...pin } of clean.authorized_p0cd_upgrades) {
    assert.deepEqual(pin, pins.authorized_p0cd_upgrades[file]);
    assert.equal(pin.approved_git_sha256, pins.authorized_p1_paper1_basecore_upgrades[file].previous_git_sha256);
  }
  for (const { path: file, status, ...pin } of clean.authorized_p1_paper1_basecore_upgrades) {
    assert.deepEqual(pin, pins.authorized_p1_paper1_basecore_upgrades[file]);
    assert.equal(pin.approved_git_sha256, pins.authorized_lote_ab_upgrades[file].previous_git_sha256);
  }
  assert.equal(clean.authorized_lote_ab_upgrades.length, 3);
  for (const { path: file, ...entry } of clean.authorized_lote_ab_upgrades) {
    const { status, ...pin } = entry;
    assert.deepEqual(pin, pins.authorized_lote_ab_upgrades[file]);
    assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
    assert.equal(pin.approved_git_sha256, pins.authorized_paper4_paper10_upgrades[file].previous_git_sha256);
  }
  assert.deepEqual([clean.tracked_immutable, clean.authorized_upgrades], [420, 15]);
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
    assert.ok(["EXACT_DISK_MATCH", "LF_NORMALIZED_MATCH"].includes(status));
    mutate(path.join(temp, file), b => { b[0] ^= 1; return b; }, () => {
      const result = evaluate(temp, true);
      assert.equal(result.verdict, "POSTMERGE_CONSERVATION_FAIL");
      assert.deepEqual(result.failures.map(e => [e.path, e.reason]), [[file, "CONTENT_MISMATCH"]]);
    });
  }
  for (const lib of ["QICNLean", "QICNLeanV2"]) {
    const dir = path.join("lean", lib);
    fs.cpSync(path.join(FRAMEWORK, dir), path.join(root, dir), { recursive: true });
    fs.copyFileSync(path.join(FRAMEWORK, dir + ".lean"), path.join(root, dir + ".lean"));
  }
  fs.mkdirSync(path.dirname(path.join(root, matrix)), { recursive: true });
  for (const ext of [".md", ".json"]) fs.copyFileSync(path.join(FRAMEWORK, matrix + ext), path.join(root, matrix + ext));
  // Temporary sources stay raw in coverage, including the deliberately invalid CRLF copy.
  for (const [name, ns] of modules) {
    const filename = source(root, name);
    const lf = read(filename).replace(/\r\n/gu, "\n");
    const crlf = lf.replace(/\n/gu, "\r\n");
    assert.equal(windowsText(crlf, Buffer.from(lf)), lf);
    assert.equal(windowsText(crlf, null), lf);
    assert.throws(() => windowsText(crlf, Buffer.from(crlf)), assert.AssertionError);
    assert.throws(() => checkModule(crlf, ns), assert.AssertionError);
    fs.writeFileSync(filename, lf);
  }
  checkImports(root);
  coverage(root, suite);
  const rejectCoverage = () => assert.throws(() => coverage(root, suite), assert.AssertionError);
  mutate(path.join(root, matrix + ".json"), b => {
    const data = JSON.parse(b);
    data.rows.find(row => row.registry_id === targets[0][0]).classification = "PENDING_MATHLIB";
    return JSON.stringify(data);
  }, rejectCoverage);
  mutate(path.join(root, matrix + ".md"), b => b.toString().replace(targets[0][0], "absent"), rejectCoverage);
  const file = source(root, modules[targets[0][1]][0]);
  for (const token of [...forbidden, "Blueprint"]) mutate(file, b => b + "-- " + token + "\n", rejectCoverage);
  mutate(file, b => b.toString().replace(/\n/gu, "\r\n"), rejectCoverage);
  mutate(file, b => b + "--" + "x".repeat(99) + "\n", rejectCoverage);
  mutate(file, b => b + "\n".repeat(1500 - (b.toString().split("\n").length - 1)), rejectCoverage);
  mutate(file, b => b + "theorem A.b : True := trivial\n", rejectCoverage);
  mutate(file, b => b.toString().replace("theorem " + targets[0][2][0], "theorem absent"), rejectCoverage);
  mutate(file, b => b + "namespace Extra\nend Extra\n", rejectCoverage);
  mutate(file, b => b.toString().replace("human_review_signed=false", "human_review_signed=true"), rejectCoverage);
  mutate(file, b => "import Mathlib.Outside\n" + b, () => assert.throws(() => checkImports(root), assert.AssertionError));
  if (suite.scopeControls) {
    suite.scopeControls(change => mutate(path.join(root, matrix + ".json"), bytes => {
      const data = JSON.parse(bytes);
      change(data.rows);
      return JSON.stringify(data);
    }, rejectCoverage));
  }
  return rejected;
}

function runFoundationSuite(suite) {
  const sources = checkImports(FRAMEWORK);
  assert.equal(sources, suite.expectedSources);
  const theorems = coverage(FRAMEWORK, suite);
  assert.equal(theorems, suite.expectedTheorems);
  const rejected = withTemporaryDirectory("qicn-p0-", temp => controls(temp, suite));
  console.log(JSON.stringify({ policy_boundary: POLICY_BOUNDARY,
    verdict: suite.verdict, promoted: suite.targets.length, modules: suite.modules.length,
    theorems, sources, mathlib_imports: 94, counts, rejected, ...BOUNDARY
  }));
}

module.exports = { runFoundationSuite };
if (require.main === module) {
  runFoundationSuite({ modules, targets, priority: 0, moduleCount: 5, targetCount: 29, expectedSources: 132, expectedTheorems: 131, verdict: "P0_AB_FOUNDATIONS_PASS" });
}
