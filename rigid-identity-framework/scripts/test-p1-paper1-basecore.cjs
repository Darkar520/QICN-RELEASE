#!/usr/bin/env node
"use strict";

// BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false

const assert = require("node:assert/strict");
const { sha256 } = require("./lib/phase1b-runtime.cjs");
const { runFoundationSuite } = require("./test-p0ab-foundations.cjs");

// Keep the contract independent of the live matrix and of the Lean source parser.
const modules = [
  ["QICNP1Paper1WedgeAndEnergy", "QICNLean.P1.Paper1WedgeAndEnergy"],
  ["QICNP1Paper1SystemsAndInformation", "QICNLean.P1.Paper1SystemsAndInformation"],
  ["QICNP1BaseCoreNullAndSymbolicWitnesses", "QICNLean.P1.BaseCoreNullAndSymbolicWitnesses"],
  ["QICNP1BaseCoreFiniteCodesAndBridge", "QICNLean.P1.BaseCoreFiniteCodesAndBridge"],
  ["QICNP1BaseCoreReadoutsAndStability", "QICNLean.P1.BaseCoreReadoutsAndStability"],
  ["QICNP1BaseCoreOperationalCertificates", "QICNLean.P1.BaseCoreOperationalCertificates"]
];
const targets = [
  ["paper1:corollary:cor-indivisible", 1, [
    "cor_indivisible"
  ]],
  ["paper1:proposition:prop-wedge-energy-regimes", 0, [
    "compatible",
    "ordered_stages",
    "unit_energy_lower",
    "unlock_minimum",
    "unlock_energy",
    "motion_energy",
    "worst_minimum",
    "contraction_deformation",
    "contraction_energy",
    "protocol_exhaustive",
    "damage_mass",
    "protected_mass",
    "prop_wedge_energy_regimes",
    "enlarged_sector_negative_control",
    "protected_equality_refuted"
  ]],
  ["paper1:theorem:thm-spectral-coupling", 0, [
    "thm_spectral_coupling"
  ]],
  ["paper1:proposition:prop-causal-rigid", 1, [
    "intervention_pushforwards",
    "prop_causal_rigid"
  ]],
  ["paper1:theorem:thm-stratification", 1, [
    "rigidity_top_iff",
    "thm_stratification"
  ]],
  ["paper1:theorem:thm-uniqueness", 1, [
    "thm_uniqueness"
  ]],
  ["paper1:corollary:cor-identity-forcing", 1, [
    "cor_identity_forcing",
    "conditional_attraction"
  ]],
  ["paper1:corollary:cor-nodup", 1, [
    "cor_nodup"
  ]],
  ["paper1:corollary:necessity-of-retroinduction-l998", 1, [
    "necessity_of_retroinduction"
  ]],
  ["paper1:lemma:lem-isolation-properties", 1, [
    "row_cross_entropy",
    "coarsening",
    "relabeling",
    "isolation_zero"
  ]],
  ["paper1:proposition:prop-a0-closed", 1, [
    "R0_transport",
    "R0_unrestricted",
    "prop_a0_closed_law_only_refuted"
  ]],
  ["paper1:proposition:prop-cardinality", 1, [
    "prop_cardinality"
  ]],
  ["paper1:theorem:thm-cutpoint-product-atomicity", 0, [
    "axes_independent",
    "infinite_affine_dimension",
    "wedge_connected",
    "wedge_cut_point",
    "punctured_product",
    "thm_cutpoint_product_atomicity"
  ]],
  ["basecore:theorem:thm-non-simulability", 3, [
    "thm_non_simulability",
    "response_class",
    "exact_code_iff"
  ]],
  ["basecore:proposition:prop-basecore-irreducible-control", 3, [
    "coupled_coordinates",
    "two_readings",
    "prop_basecore_irreducible_control",
    "independent_product"
  ]],
  ["basecore:corollary:ccr-phenomenology-is-invariant-l468", 4, [
    "ccr_invariance"
  ]],
  ["basecore:lemma:lem-cell-average-error", 3, [
    "cell_average_error"
  ]],
  ["basecore:proposition:prop-ablation-prediction", 5, [
    "prop_ablation_prediction",
    "replacement_control"
  ]],
  ["basecore:proposition:prop-continuity-nonnull-relevance", 5, [
    "prop_continuity_nonnull_relevance",
    "shrinking_margin_control"
  ]],
  ["basecore:proposition:prop-invariant-necessity", 5, [
    "prop_invariant_necessity",
    "common_support"
  ]],
  ["basecore:proposition:prop-legibility", 5, [
    "prop_legibility"
  ]],
  ["basecore:proposition:prop-legibility-dependence", 5, [
    "prop_legibility_dependence",
    "code_cardinality"
  ]],
  ["basecore:proposition:prop-qop-welldefined", 5, [
    "prop_qop_welldefined"
  ]],
  ["basecore:proposition:prop-threshold-sensitive-boundary", 5, [
    "minimum_lipschitz",
    "prop_threshold_sensitive_boundary",
    "threshold_band",
    "flat_control"
  ]],
  ["basecore:proposition:single-rupture-witnesses-create-false-positives-l282", 5, [
    "single_rupture_false_positive"
  ]],
  ["basecore:theorem:certified-criterion-membership-l354", 5, [
    "certified_criterion_membership",
    "common_support",
    "prop_qop_welldefined"
  ]],
  ["basecore:theorem:thm-dichotomy", 4, [
    "thm_dichotomy",
    "continuous_fragmentable"
  ]],
  ["basecore:theorem:thm-finite-cut-minimax", 3, [
    "midpoint_error",
    "risk_lower",
    "optimal_prefix",
    "thm_finite_cut_minimax"
  ]],
  ["basecore:theorem:thm-invariant-basis-minimality", 5, [
    "thm_invariant_basis_minimality"
  ]],
  ["basecore:theorem:thm-rupture", 5, [
    "thm_rupture",
    "replacement_control"
  ]],
  ["basecore:theorem:thm-readout-loss-stability", 4, [
    "modulus_max",
    "modulus_limit",
    "loss_extrema",
    "score_estimate",
    "thm_readout_loss_stability"
  ]],
  ["basecore:corollary:cor-forced-non-nullity", 2, [
    "cor_forced_non_nullity"
  ]],
  ["basecore:corollary:no-structural-continuity-guarantee-for-finite-mass-l435", 4, [
    "continuous_fragmentable"
  ]],
  ["basecore:lemma:lem-null-bridge", 2, [
    "lem_null_bridge"
  ]],
  ["basecore:proposition:deformable-identity-admits-only-fragmentable-phenomenology-l519", 4, [
    "deformable_branch",
    "thm_dichotomy"
  ]],
  ["basecore:proposition:null-identity-excludes-persistent-phenomenology-l511", 4, [
    "mass_label_independence",
    "thm_minimality"
  ]],
  ["basecore:proposition:parameter-family-persistence-is-not-state-spectrum-l347", 4, [
    "parameter_family_control"
  ]],
  ["basecore:proposition:prop-complete-necessary", 4, [
    "prop_complete_necessary"
  ]],
  ["basecore:proposition:prop-complexity-only-negative-control", 5, [
    "prop_complexity_only_negative_control"
  ]],
  ["basecore:proposition:prop-integrity-first", 5, [
    "prop_integrity_first"
  ]],
  ["basecore:proposition:prop-metric-compat", 4, [
    "prop_unique_phi",
    "e1_approximation",
    "prop_metric_compat",
    "finite_readouts_continuous",
    "common_lipschitz",
    "limit_modulus_control"
  ]],
  ["basecore:proposition:prop-profinite-bound", 2, [
    "prop_profinite_bound",
    "reset_witness"
  ]],
  ["basecore:proposition:prop-readout-continuity-control", 4, [
    "prop_readout_continuity_control"
  ]],
  ["basecore:proposition:prop-symbolic-bound", 2, [
    "prop_symbolic_bound",
    "full_shift_unchanged",
    "complement_motion",
    "symbolic_counterexample",
    "prop_symbolic_bound_refuted",
    "reset_cost",
    "reset_deformation",
    "reset_witness"
  ]],
  ["basecore:proposition:prop-ternary-arbitrary-code", 3, [
    "endpoint_value",
    "endpoint_separation",
    "risk_lower",
    "optimal_prefix",
    "prop_ternary_arbitrary_code"
  ]],
  ["basecore:proposition:prop-unique-phi", 4, [
    "prop_unique_phi"
  ]],
  ["basecore:proposition:rigid-identity-forces-continuous-phenomenology-l527", 4, [
    "rigid_branch"
  ]],
  ["basecore:theorem:thm-e0-necessary", 4, [
    "thm_e0_necessary"
  ]],
  ["basecore:theorem:thm-forced-continuity", 4, [
    "e1_approximation",
    "thm_forced_continuity",
    "rigid_branch"
  ]],
  ["basecore:theorem:thm-forced-phenomenological-closure", 2, [
    "thm_forced_phenomenological_closure"
  ]],
  ["basecore:theorem:thm-fragmentation", 4, [
    "thm_fragmentation"
  ]],
  ["basecore:theorem:thm-minimal-positive-regime", 2, [
    "thm_minimal_positive_regime"
  ]],
  ["basecore:theorem:thm-minimality", 4, [
    "thm_minimality"
  ]],
  ["basecore:theorem:thm-null-categorical-universality", 2, [
    "thm_null_categorical_universality",
    "image_lipschitz"
  ]],
  ["basecore:theorem:thm-rigidity-inheritance", 2, [
    "thm_rigidity_inheritance",
    "resistance_pullback"
  ]],
  ["basecore:theorem:thm-h3-necessary", 4, [
    "thm_h3_necessary",
    "prop_complete_necessary"
  ]],
];

// Original complete rows from the P0-C/D revision, in JSON and Markdown.
const excluded = [
  ["basecore:proposition:boundary-discipline-l17",
    "6a9b9891bd865160bb3a9a8c6c91a7fcf6729674ab8eb538eec92435067b38ca",
    "38a8d673eefdb8e26047e6965ce590a5b367785c166f84a61bc3c9bd4f3684d9"],
  ["basecore:proposition:no-automatic-downstream-promotion-l63",
    "b697602c7f8815c9651a48d45bd8f5b776c06a230fd8275d7adbeaacc58ba466",
    "4993674b752a9ede81a625ee74310917aa33ca242602044ff0d128c45a81921f"],
  ["basecore:proposition:boundary-preservation-under-finite-implementations-l79",
    "b643d5d6a41818d2dde962a82027165e0822eafdcb06e09f0078e8a9638bddd0",
    "da47193a846e775c69b09f20486bd9e34943d8d076e73746f6c9f8178d7517ca"],
];

function checkScope(rows, md) {
  const paper = rows.filter(row => row.paper === "paper1");
  const core = rows.filter(row => row.paper === "basecore");
  const exact = row => row.classification === "EXACT_MATCH";
  assert.deepEqual([paper.length, paper.filter(exact).length], [49, 49]);
  assert.deepEqual([core.length, core.filter(exact).length], [107, 104]);
  assert.equal(targets.filter(([id]) => id.startsWith("paper1:")).length, 13);
  assert.equal(targets.filter(([id]) => id.startsWith("basecore:")).length, 43);
  for (const [id, jsonSHA, mdSHA] of excluded) {
    const row = core.find(item => item.registry_id === id);
    assert.equal(row?.classification, "EMPIRICAL_OR_PROTOCOL_BOUNDED");
    assert.equal(sha256(JSON.stringify(row)), jsonSHA);
    const lines = md.filter(line => line.startsWith("| `" + id + "` |"));
    assert.equal(lines.length, 1);
    assert.equal(sha256(lines[0]), mdSHA);
  }
  for (const [id, , names] of targets) {
    const row = rows.find(item => item.registry_id === id);
    assert.equal(row.paper, id.split(":")[0]);
    assert.ok(names.length > 0);
  }
}

function scopeControls(reject) {
  // Preserve the global counts during the illicit promotion.
  for (const [id] of excluded) {
    reject(rows => {
      const bounded = rows.find(row => row.registry_id === id);
      const other = rows.find(row => row.paper === "basecore" && row.priority !== 0 &&
        row.classification === "EXACT_MATCH" && !targets.some(([key]) => key === row.registry_id));
      [bounded.classification, other.classification] = [other.classification, bounded.classification];
    });
  }
  reject(rows => { rows.find(row => row.registry_id === excluded[0][0]).fidelity_notes += "!"; });
  reject(rows => { rows.find(row => row.registry_id === targets[0][0]).remaining_obligations = ["open"]; });
}

runFoundationSuite({
  modules, targets, priority: 1, moduleCount: 6, targetCount: 56, expectedSources: 134, expectedTheorems: 162,
  checkScope, scopeControls, verdict: "P1_PAPER1_BASECORE_PASS"
});
