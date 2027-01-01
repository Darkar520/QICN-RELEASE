#!/usr/bin/env node
"use strict";

// BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false

const { runFoundationSuite } = require("./test-p0ab-foundations.cjs");

// Pin both the module and the theorem names independently of the matrix.
const modules = [
  ["QICNP0C1RigidityStabilityAndPolish", "QICNLean.P0C.RigidityStabilityAndPolish"],
  ["QICNP0C2AtomicityCantorWedgeAndInfo", "QICNLean.P0C.AtomicityCantorWedgeAndInfo"],
  ["QICNP0D1BudgetPrefixAndForwardObstructions", "QICNLean.P0D.BudgetPrefixAndForwardObstructions"],
  ["QICNP0D2RegimeNullAndWitnessClosure", "QICNLean.P0D.RegimeNullAndWitnessClosure"],
  ["QICNP0D3StoneDiracClosureAndGrammar", "QICNLean.P0D.StoneDiracClosureAndGrammar"]
];
const targets = [
  ["basecore:theorem:thm-rigidity", 0, [
    "thm_rigidity",
    "rigidity_directed_lift",
    "rigidity_recurrence_bound",
    "fiber_lift_implies_surjective",
    "rigidity_rig2_blowup_control"
  ]],
  ["paper1:proposition:prop-weighted-history", 0, [
    "prop_weighted_history_paper1",
    "prop_weighted_history_converse_nonvanishing"
  ]],
  ["paper1:lemma:lem-stability", 0, [
    "lem_stability",
    "rigidity_directed_lift"
  ]],
  ["paper1:theorem:thm-rigidity", 0, [
    "thm_rigidity_coherent_transport"
  ]],
  ["paper1:corollary:isomorphism-under-vanishing-deformation-l425", 0, [
    "cor_small_displacement_uniform_convergence"
  ]],
  ["paper3:theorem:thm-compact-polish-consistency", 0, [
    "thm_compact_polish_consistency",
    "capped_product_metric_polish",
    "cappedStage_completeSpace",
    "capped_tail_tendsto_zero",
    "polish_noncompact_empty_limit_control"
  ]],
  ["paper1:proposition:prop-product-clamp-certificate", 1, [
    "prop_product_clamp_certificate",
    "clamp_slice_hausdorffEDist_eq",
    "unit_square_clamp_sharp"
  ]],
  ["paper1:lemma:lem-cantor-product-obstruction", 1, [
    "lem_cantor_product_obstruction",
    "cantorFlip_image_univ",
    "cantorFlipCost_le_half"
  ]],
  ["paper1:proposition:prop-wedge-cartesian-gap", 1, [
    "prop_wedge_cartesian_gap",
    "wedge_cartesian_gap_no_diam",
    "wedge_cartesian_gap_sharp_half_cube"
  ]],
  ["paper1:theorem:thm-wedge-bilipschitz-gap", 1, [
    "thm_wedge_bilipschitz_gap"
  ]],
  ["paper1:proposition:prop-wedge-degenerate-controls", 1, [
    "prop_wedge_degenerate_controls",
    "leftShiftInsert_ortho_norm_sq",
    "leftShiftInsert_wedge_disp"
  ]],
  ["paper1:theorem:thm-info-isolation", 1, [
    "thm_info_isolation",
    "thm_info_isolation_measurable",
    "prefix_recovery_iff_injective",
    "binary_right_inverse_not_left_inverse",
    "deterministic_joint_entropy_eq"
  ]],
  ["basecore:proposition:thm-noprogressive", 2, [
    "prop_basecore_noprogressive"
  ]],
  ["basecore:theorem:approximation-barrier-l213", 2, [
    "thm_approximation_barrier",
    "binPrefixDist_eq_weighted_sup",
    "binary_prefix_code_lower_bound",
    "binary_prefix_code_upper_bound",
    "binary_horizon_exact_recovery_iff"
  ]],
  ["paper1:proposition:prop-necessity", 2, [
    "prop_necessity",
    "prop_necessity_alternating_r0_control"
  ]],
  ["paper1:theorem:thm-noprogressive", 2, [
    "thm_paper1_noprogressive"
  ]],
  ["paper1:proposition:non-optionality-of-aleph-l1036", 2, [
    "prop_non_optionality_of_aleph"
  ]],
  ["paper1:theorem:thm-nosemigroup", 2, [
    "thm_nosemigroup"
  ]],
  ["paper1:theorem:complexity-lower-bound-for-ccr-simulation-l1502", 2, [
    "thm_complexity_lower_bound_ccr",
    "binary_horizon_exact_recovery_iff"
  ]],
  ["paper1:corollary:impossibility-of-perfect-simulation-l1510", 2, [
    "cor_impossibility_of_perfect_simulation",
    "binary_horizon_exact_recovery_iff"
  ]],
  ["basecore:theorem:thm-e1-necessary", 3, [
    "thm_e1_necessary",
    "e1_limit_exists_unique",
    "altHarmonic_converges_without_summable_majorant"
  ]],
  ["basecore:theorem:thm-e2-necessary", 3, [
    "thm_e2_necessary"
  ]],
  ["basecore:proposition:prop-exact-e1-obstruction", 3, [
    "prop_exact_e1_obstruction"
  ]],
  ["basecore:proposition:prop-transport-control", 3, [
    "prop_transport_control"
  ]],
  ["basecore:lemma:phenomenology-inherits-rigidity-l586", 3, [
    "lem_phenomenology_inherits_rigidity",
    "prop_transport_control"
  ]],
  ["basecore:theorem:thm-phenomenological-instability", 3, [
    "thm_phenomenological_instability"
  ]],
  ["basecore:theorem:thm-universal-intensity-bound", 3, [
    "thm_universal_intensity_bound",
    "thm_phenomenological_instability"
  ]],
  ["basecore:theorem:thm-null-simulation-lower-bound", 3, [
    "thm_null_simulation_lower_bound"
  ]],
  ["basecore:theorem:thm-null-closure-by-non-alternatives", 3, [
    "thm_null_closure_by_non_alternatives"
  ]],
  ["basecore:proposition:prop-grammar-transport-prediction", 4, [
    "prop_grammar_transport_prediction",
    "conjugacy_transports_cop"
  ]],
  ["paper1:theorem:thm-stone-classification", 4, [
    "thm_stone_classification",
    "discreteFinStage_discreteTopology",
    "probSimplex_isCompact",
    "pushforwardBond_mix"
  ]],
  ["paper1:corollary:cor-obs-morphism", 4, [
    "cor_obs_morphism",
    "diracSimplex_injective",
    "pushforwardBond_dirac"
  ]],
  ["paper1:lemma:lem-canonical-closure", 4, [
    "lem_canonical_closure"
  ]],
];

runFoundationSuite({ modules, targets, priority: 0, moduleCount: 5, targetCount: 33, expectedSources: 134, expectedTheorems: 89, verdict: "P0_CD_FOUNDATIONS_PASS" });
