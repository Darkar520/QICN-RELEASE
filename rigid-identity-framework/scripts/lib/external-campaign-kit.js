"use strict";

const path = require("node:path");
const { analyzeManifest, sha256 } =
  require("../external-session-zero-adjudicator-v30");
const { foundationChecks } = require("../external-session-zero-adjudicator-v31");
const { exactAr1ProfileNll } = require("./gls-statistics");
const { EXPECTED_INVARIANTS } = require("./bridge-estimator-verification");
const { certifyFiniteBridge, INVARIANT_IDS } = require("./operational-measurements");
const { DRY_RUN, verifyProvenance, verifyBlindProvenance, exactKeys, isDigest } = require("./campaign-provenance");
const { ARMS, PULSE_ARMS, computeBlindScores, sameBlindScores, simultaneousInterval,
  marginSample, evaluateCn3, finiteUnit } = require("./campaign-cn3");
const { adjudicateBlockDistinguishability, wholeBlockPermutation } = require("./independent-block-inference");

const LEGACY_H4_NAMES = [...EXPECTED_INVARIANTS];

function validateBlindDesign(bundle) {
  const { design, calibration, acquisition_lineage: lineage, schedule } = bundle.artifacts;
  const designKeys = ["schema", "evidence_label", "evaluator_sha256", "instrument_role", "alpha", "minimum_margin",
    "minimum_pulse_contrast", "response_noise_sigma", "mi_ceiling", "tolerance_budget", "time_series", "pulse",
    "assignment_risk", "missingness", "stopping", "rival_ids", "cn3", "bridge_model", "types", "theorem_anchors"];
  if (!exactKeys(design, Object.hasOwn(design, "prefix_restriction_checks") ? [...designKeys, "prefix_restriction_checks"] : designKeys)
      || !exactKeys(calibration, ["schema", "source_id", "h", "rivals", "calibration_mean", "calibration_blocks"])
      || design.schema !== "qicn.campaign-design.v1" || design.evidence_label !== bundle.origin
      || typeof design.instrument_role !== "string" || !design.instrument_role.trim()
      || design.missingness !== "quarantine_missing_or_out_of_schedule" || design.stopping !== "fixed_independent_block_count"
      || calibration.schema !== "qicn.campaign-calibration.v1"
      || !Array.isArray(design.rival_ids) || design.rival_ids.length < 2
      || !["history_free", "uncoupled"].every(id => design.rival_ids.includes(id))
      || !design.rival_ids.every(id => typeof id === "string" && /^[a-z][a-z0-9_]*$/.test(id))
      || new Set(design.rival_ids).size !== design.rival_ids.length
      || !Number.isFinite(design.alpha) || design.alpha <= 0 || design.alpha > 0.05
      || ![design.response_noise_sigma, design.minimum_margin, design.minimum_pulse_contrast, design.tolerance_budget]
        .every(value => finiteUnit(value) && value > 0)
      || !Number.isFinite(design.mi_ceiling) || design.mi_ceiling <= 0 || design.mi_ceiling > 0.8
      || !exactKeys(design.theorem_anchors, ["H1", "H2", "H3", "H4"])
      || !Object.values(design.theorem_anchors).every(anchor => typeof anchor === "string" && anchor.trim())
      || !exactKeys(calibration.rivals, design.rival_ids)
      || !finiteUnit(calibration.calibration_mean) || !exactKeys(calibration.h, ["coordinate"]) || calibration.h.coordinate !== 0
      || !exactKeys(design.time_series, ["kind", "ar1_within_block", "rho", "time_points", "score_step"])
      || !Number.isInteger(design.time_series?.time_points) || design.time_series.time_points < 5
      || design.time_series.score_step !== 2 || design.cn3?.protocol !== "bridge_cn3_extension_v1"
      || !Array.isArray(schedule) || !schedule.length || schedule.some(unit => !exactKeys(unit, ["id", "unit"])
        || unit.unit !== "normalized phase-score" || typeof unit.id !== "string" || !unit.id.length)) {
    throw new Error("Malformed campaign design or holdout schema");
  }
  const { calibration_blocks: calibrationBlocks } = calibration;
  const wantedKind = bundle.origin === DRY_RUN ? "separate_simulator_stream" : "independent_external_attested";
  if (!Array.isArray(calibrationBlocks) || calibrationBlocks.length < 20
      || !calibrationBlocks.every(block => exactKeys(block, ["id", "inputs", "score"])
        && typeof block.id === "string" && block.id.length && finiteUnit(block.score)
        && exactKeys(block.inputs, design.rival_ids) && Object.values(block.inputs).every(value => [-1, 1].includes(value)))
      || new Set(calibrationBlocks.map(block => block.id)).size !== calibrationBlocks.length
      || !exactKeys(lineage, ["kind", "calibration_source_id", "reserve_source_id", "instrument_id", "labels_custody",
        "acquisition_receipt_sha256"])
      || lineage.kind !== wantedKind || lineage.calibration_source_id !== calibration.source_id
      || ![lineage.reserve_source_id, calibration.source_id, lineage.instrument_id].every(v => typeof v === "string" && v.trim())
      || lineage.reserve_source_id === lineage.calibration_source_id || lineage.labels_custody !== "unblind"
      || !isDigest(lineage.acquisition_receipt_sha256)) {
    return { blockers: ["BLOCKED_CIRCULAR_CALIBRATION"] };
  }
  const meanScore = rows => rows.reduce((sum, row) => sum + row.score, 0) / rows.length;
  const agrees = (a, b) => Number.isFinite(a) && Number.isFinite(b) && Math.abs(a - b) <= 1e-12;
  if (!agrees(calibration.calibration_mean, meanScore(calibrationBlocks)) || design.rival_ids.some(id => {
    const rival = calibration.rivals[id];
    return !exactKeys(rival, ["model", "lookup", "neutral"]) || rival.model !== "calibrated_binary_conditional_mean"
      || !exactKeys(rival.lookup, ["-1", "1"]) || rival.neutral !== 0.5
      || [-1, 1].some(value => !agrees(rival.lookup[value], meanScore(calibrationBlocks.filter(row => row.inputs[id] === value))));
  })) return { blockers: ["BLOCKED_CIRCULAR_CALIBRATION"] };
  const fitIds = new Set(calibrationBlocks.map(block => block.id));
  if (schedule.some(unit => fitIds.has(unit.id))) return { blockers: ["BLOCKED_CIRCULAR_CALIBRATION"] };
  return { fitIds, blockers: [] };
}

function scoreBlind(bundle) {
  const { design, calibration, observations_sealed: observations, predictions, schedule } = bundle.artifacts;
  const checked = validateBlindDesign(bundle);
  if (checked.blockers.length) return checked;
  const scores = computeBlindScores(observations, predictions, { ...design.time_series, h_coordinate: calibration.h.coordinate });
  const ids = new Set(schedule.map(unit => unit.id));
  if (ids.size !== schedule.length || ids.size !== scores.length || scores.some(row => !ids.has(row.id))) {
    throw new Error("Score outside frozen schedule");
  }
  return { ...checked, scores };
}

function blindCampaign(directory, trust) {
  const provenance = verifyBlindProvenance(directory, trust);
  if (provenance.blockers.length) return provenance;
  return scoreBlind(provenance);
}

function prepareAnalysis(bundle) {
  const { labels, blind_scores: closedBlindScores, calibration, design } = bundle.artifacts;
  const blind = scoreBlind(bundle);
  if (blind.blockers.length) return blind;
  if (!exactKeys(labels, ["salt", "blocks"]) || !Array.isArray(labels.blocks) || labels.blocks.length < 20) {
    throw new Error("Malformed opened labels");
  }
  if (labels.blocks.some(block => blind.fitIds.has(block.id) || blind.fitIds.has(block.donor_id))) {
    return { blockers: ["BLOCKED_CIRCULAR_CALIBRATION"] };
  }
  if (!sameBlindScores(closedBlindScores, blind.scores)) return { blockers: ["BLOCKED_BLINDING_QUARANTINE"] };
  const rows = new Map(blind.scores.map(row => [row.id, row]));
  const used = new Set();
  const allArms = [...ARMS, ...PULSE_ARMS];
  const independenceKeys = ["id", "donor_id", "donor_history_sha256"];
  if (independenceKeys.some(key => new Set(labels.blocks.map(block => block[key])).size !== labels.blocks.length)) {
    return { blockers: ["BLOCKED_CAMPAIGN_BLOCK_INDEPENDENCE"] };
  }
  if (labels.blocks.some(block => !exactKeys(block, ["id", "assigned_class", "exchangeability_group", "donor_id",
    "donor_history_sha256", "arms"]) || ![0, 1].includes(block.assigned_class)
    || typeof block.exchangeability_group !== "string" || !block.exchangeability_group.length || !Array.isArray(block.arms))) {
    throw new Error("Invalid matched block metadata");
  }
  const blocks = labels.blocks.map(block => ({
    ...block,
    arms: allArms.map(name => {
      const arm = block.arms.find(candidate => candidate.name === name);
      if (!arm || !rows.has(arm.id) || used.has(arm.id) || block.arms.length !== allArms.length
          || !exactKeys(arm, ["id", "name", "plasticity", "physical_sha256", "future_input_sha256", "context_sha256",
            "clock_randomness_sha256", "history_sha256"])) throw new Error("Invalid blind label linkage");
      used.add(arm.id);
      return { ...arm, ...rows.get(arm.id) };
    })
  }));
  if (used.size !== rows.size) throw new Error("Unassigned frozen schedule row");
  const boundRivals = blind.scores.every(row => exactKeys(row.rival_inputs, design.rival_ids)
    && exactKeys(row.rival_predictions, design.rival_ids) && design.rival_ids.every(id => {
      const input = row.rival_inputs[id];
      const rival = calibration.rivals[id];
      const forecast = input === 0 ? rival.neutral : rival.lookup[input];
      return [-1, 0, 1].includes(input) && Number.isFinite(forecast) && Math.abs(forecast - row.rival_predictions[id]) <= 1e-12;
    }));
  return { blocks, blockers: [], boundRivals };
}

function temporalChecks(blocks, design) {
  const policy = design.time_series;
  const isExpectedDesign = policy?.kind === "independent_matched_blocks"
    && policy.ar1_within_block === true && Number.isFinite(policy.rho) && Math.abs(policy.rho) < 0.98
    && Number.isInteger(policy.time_points) && policy.time_points > 3;
  if (!isExpectedDesign) return { pass: false, reason: "Dependence model or independent units missing" };
  let likelihood = 0;
  const innovations = [];
  const residuals = [];
  for (const block of blocks) {
    const sham = block.arms.find(arm => arm.name === "sham");
    const series = sham.serial_observations.map((value, i) => value - sham.serial_predictions[i]);
    likelihood += exactAr1ProfileNll(series, policy.rho).nll;
    residuals.push(series);
    innovations.push(series.slice(1).map((value, i) => value - policy.rho * series[i]));
  }
  const lagOne = traces => {
    let cross = 0;
    let squares = 0;
    let increments = 0;
    for (const series of traces) {
      for (let i = 0; i < series.length; i++) {
        squares += series[i] ** 2;
        if (i > 0) {
          cross += series[i - 1] * series[i];
          increments += (series[i] - series[i - 1]) ** 2;
        }
      }
    }
    return { rho: squares > 0 ? cross / squares : null, dw: squares > 0 ? increments / squares : null };
  };
  const transformed = lagOne(innovations);
  const raw = lagOne(residuals);
  const innovationsRho = transformed.rho;
  return { pass: Number.isFinite(likelihood) && innovationsRho !== null && Math.abs(innovationsRho) <= 0.2,
    rho: policy.rho, residual_lag1: raw.rho, innovation_lag1: innovationsRho,
    innovation_durbin_watson_within_blocks: transformed.dw,
    ar1_gaussian_profile_quasilikelihood_sum_diagnostic: likelihood, independent_block_count: blocks.length };
}

function matchedPulse(blocks, design, alpha) {
  const p = design.pulse;
  if (!exactKeys(p, ["negative_equivalence_margin", "return_gain", "sensing_gain", "amplitude", "beta", "path_tolerance", "readout_phase_scale"])
      || !Object.values(p).every(value => Number.isFinite(value) && value > 0)
      || p.return_gain > 1 / 128 || p.sensing_gain > 1 / 64 || p.amplitude > 1 / 4 || p.beta > 1 / 4
      || p.negative_equivalence_margin >= design.minimum_pulse_contrast) throw new Error("Malformed pulse contract");
  const bodyResponse = p.sensing_gain * Math.sin(2 * Math.PI * p.return_gain * p.amplitude);
  const worldResponse = p.beta * bodyResponse;
  if (p.path_tolerance >= worldResponse / 2) throw new Error("Pulse precision cannot distinguish the nominal path response from zero");
  const active = [];
  const disabled = [];
  const randomizedHistory = [];
  let matching = true;
  let bodyError = 0;
  let worldError = 0;
  for (const block of blocks) {
    const { sham, erase, no_pulse: none, feedback_off: feedbackOff, sensing_off: sensingOff } =
      Object.fromEntries(block.arms.map(arm => [arm.name, arm]));
    const sign = 2 * block.assigned_class - 1;
    const shared = ["physical_sha256", "history_sha256", "clock_randomness_sha256", "context_sha256"];
    matching &&= [none, feedbackOff, sensingOff].every(arm => arm.plasticity === sham.plasticity
      && shared.every(key => isDigest(arm[key]) && arm[key] === sham[key]))
      && [feedbackOff, sensingOff].every(arm => arm.future_input_sha256 === sham.future_input_sha256)
      && isDigest(none.future_input_sha256) && none.future_input_sha256 !== sham.future_input_sha256;
    active.push(sign * (sham.z_op - none.z_op));
    disabled.push(sign * (feedbackOff.z_op - none.z_op));
    randomizedHistory.push(sign * (sham.z_op - erase.z_op));
    bodyError = Math.max(bodyError, Math.abs(sign * (sham.f[4] - sensingOff.f[4]) - bodyResponse));
    worldError = Math.max(worldError, Math.abs(sham.f[5] - sensingOff.f[5] - worldResponse));
  }
  const bound = values => simultaneousInterval(values, values.map(() => 2), alpha, 3);
  const positive = bound(active);
  const cut = bound(disabled);
  const history = bound(randomizedHistory);
  const matchedCut = cut.lower >= -p.negative_equivalence_margin && cut.upper <= p.negative_equivalence_margin;
  const pathsPass = bodyError <= p.path_tolerance && worldError <= p.path_tolerance;
  const pass = matching && positive.lower >= design.minimum_pulse_contrast && matchedCut && pathsPass;
  return { pass, unit: "normalized phase score; path contrasts in normalized port units", matched_blocks: matching,
    positive, feedback_cut: cut, randomized_history_contrast: history, matched_cut: matchedCut,
    phase_response_turns: p.return_gain * p.amplitude,
    phase_response_normalized_expected: p.readout_phase_scale * p.return_gain * p.amplitude,
    body_response: bodyResponse, world_response: worldResponse, max_body_path_error: bodyError,
    max_world_path_error: worldError, paths_pass: pathsPass };
}

function assignmentChecks(blocks, design, alpha) {
  const { assignment_risk: policy } = design;
  if (!exactKeys(policy, ["gamma", "abstain_radius", "cut", "minimum_coverage", "margin", "permutation_alpha", "leak_model", "leak_cap"])
      || !finiteUnit(policy.cut) || policy.cut === 0 || policy.cut === 1 || !Number.isFinite(policy.abstain_radius)
      || policy.abstain_radius < 0 || policy.abstain_radius >= Math.min(policy.cut, 1 - policy.cut)
      || !Number.isFinite(policy.permutation_alpha) || policy.permutation_alpha <= 0 || policy.permutation_alpha >= 0.05) {
    throw new Error("Malformed block risk design");
  }
  const records = blocks.map(block => {
    const offset = block.arms.find(arm => arm.name === "sham").z_op - policy.cut;
    return { id: block.id, group: block.exchangeability_group, label: block.assigned_class,
      guess: Math.abs(offset) <= policy.abstain_radius ? null : Number(offset > 0) };
  });
  const inference = adjudicateBlockDistinguishability(records, {
    gamma: policy.gamma, alphaCoverage: alpha / 2, alphaError: alpha / 2,
    leakModel: policy.leak_model, leakCap: policy.leak_cap, minimumCoverage: policy.minimum_coverage, margin: policy.margin
  });
  const permutation = wholeBlockPermutation(records);
  const permutationPass = permutation.pValueUpper <= policy.permutation_alpha;
  return { pass: inference.pass && permutationPass, inference, permutation,
    scope: "Decoding the preregistered randomized pulse class; the applicable leakage null is conditional on the audited design" };
}

function checkRivalSuite(blocks, design, calibration) {
  const lamb = design.cn3.cost_weight;
  const sham = blocks.map(block => block.arms.find(arm => arm.name === "sham"));
  if (sham.some(arm => !arm || !design.rival_ids.every(id => finiteUnit(arm.rival_predictions?.[id])))) {
    return { pass: false, blockers: ["BLOCKED_STRAW_MAN_RIVAL"] };
  }
  const observed = sham.map(arm => arm.z_op);
  const avg = values => values.reduce((sum, val) => sum + val, 0) / values.length;
  const variance = values => values.reduce((sum, val) => sum + (val - avg(values)) ** 2, 0) / values.length;
  const observedVariance = variance(observed);
  const byRival = Object.fromEntries(design.rival_ids.map(id => {
    const samples = sham.map(arm => marginSample(arm, id, lamb));
    const forecasts = sham.map(arm => arm.rival_predictions[id]);
    return [id, {
      margin: simultaneousInterval(samples.map(sample => sample.value), samples.map(sample => sample.width),
        design.alpha / 4, design.rival_ids.length),
      rss: sham.reduce((sum, arm) => sum + (arm.z_op - arm.rival_predictions[id]) ** 2, 0),
      variance_ratio: observedVariance > 0 ? variance(forecasts) / observedVariance : 0,
      observed_baseline_rss: sham.reduce((sum, arm) => sum + (arm.z_op - calibration.calibration_mean) ** 2, 0)
    }];
  }));
  const reports = Object.values(byRival);
  const varianceAdequate = reports.every(report => report.variance_ratio >= 0.1);
  const betterThanBaseline = reports.every(report => report.rss < report.observed_baseline_rss);
  const favorableMargin = reports.every(report => report.margin.lower >= design.minimum_margin);
  const blockers = [
    ...varianceAdequate ? [] : ["BLOCKED_STRAW_MAN_RIVAL_VARIANCE"],
    ...betterThanBaseline ? [] : ["BLOCKED_STRAW_MAN_RIVAL"],
    ...favorableMargin ? [] : ["BLOCKED_TOTAL_REPLICA_OR_INSUFFICIENT_MARGIN"]
  ];
  return { pass: blockers.length === 0, blockers, by_rival: byRival,
    strongest_rival: Object.keys(byRival).reduce((id, name) => byRival[name].rss < byRival[id].rss ? name : id) };
}

function legacyAdapter(directory, design, blocks, rival, finiteCertificate, provenance) {
  const slots = ["identity_channel_lock", "history_alignment", "response_phase",
    "gauge_stability", "intervention_fidelity", "factorization_gap"];
  const rows = blocks.map(block => {
    const { fitted_prediction, rival_predictions, z_op, f } = block.arms.find(arm => arm.name === "sham");
    return {
      id: block.id, observed_delta: z_op, qicn_prediction: fitted_prediction,
      rival_prediction: rival_predictions[rival], measurement_sigma: design.response_noise_sigma, noise_floor: 0,
      ...Object.fromEntries(slots.map((slot, i) => [slot, f[i]]))
    };
  });
  const { origin, artifactDigests } = provenance;
  const roleVerified = origin === DRY_RUN;
  const absolute = name => path.resolve(directory, name + ".json");
  const parameters = [["qicn", "qicn_prediction"], ["rival", "rival_prediction"]];
  const constants = finiteCertificate.h2.constants;
  return {
    manifest_id: "campaign-audit-adapter", status: roleVerified ? "synthetic_fixture" : "external_candidate_unverified",
    evidence_label: origin,
    dataset_path: absolute("observations_sealed"), dataset_sha256: artifactDigests.observations_sealed,
    predictor_sha256: sha256(rows.map(row => row.qicn_prediction)),
    prediction_bundle: { prediction_path: absolute("predictions"), prediction_sha256: artifactDigests.predictions },
    decision_thresholds: {
      mi_leakage_threshold: design.mi_ceiling, minimum_admissible_n: blocks.length,
      threshold_calibration_report_path: absolute("calibration"),
      threshold_calibration_report_sha256: artifactDigests.calibration,
      threshold_calibration_lineage: {
        fixture_blind: true, generated_before_fixture_scoring: true,
        external_holdout_used: !roleVerified, internal_reserved_role_verified: roleVerified
      }
    },
    measurement_points: rows, rival_model_class: rival, exclusion_log: [],
    model_parameters: {
      // One explicit frozen output-gain coordinate per comparator for the legacy
      // sensitivity check. No refit on reserve. Primary inference uses paired loss.
      qicn_free_parameters: [{ parameter_id: "qicn_output_gain" }],
      rival_free_parameters: [{ parameter_id: "rival_output_gain" }],
      parameter_sensitivity_probes: parameters.map(([model, field]) => ({
        parameter_id: model + "_output_gain", model, perturbation_size: 0.01,
        probe_protocol: "Scale the actual frozen score predictions by 1.01 with the same reserve IDs",
        baseline_predictions: rows.map(row => row[field]),
        perturbed_predictions: rows.map(row => 1.01 * row[field])
      }))
    },
    perturbation_type_registry: design.types,
    bridge_certificate: {
      latent_invariants: slots, tolerance_vector: slots.map(() => design.tolerance_budget),
      estimators: slots.map(slot => ({ estimator_id: slot, dataset_column: slot })),
      // Named legacy slots are populated with finite calibration projections solely to
      // exercise v31's shape. They are not aliases for the scientific six invariants.
      latent_invariant_definitions: LEGACY_H4_NAMES.map((slot, i) => ({
        invariant_id: slot,
        theoretical_K_i_upper_bound: Math.max(Number.EPSILON, constants[INVARIANT_IDS[i]].K_i),
        theoretical_omega_i_max: constants[INVARIANT_IDS[i]].omega_i,
        declared_epsilon_i: constants[INVARIANT_IDS[i]].epsilon_i
      })),
      factorization_claim: "Finite synthetic prefix projection and lifted phase observer",
      verified_topology: finiteCertificate.h1.ok ? design.theorem_anchors.H1 : null,
      computed_lipschitz_constants: finiteCertificate.h2.ok ? design.theorem_anchors.H2 : null,
      factorization_proof_reference: finiteCertificate.h3.ok ? design.theorem_anchors.H3 : null,
      decision_margin_report: finiteCertificate.h4.ok ? design.theorem_anchors.H4 : null
    }
  };
}

function evaluateCampaign(directory, trust) {
  const provenance = verifyProvenance(directory, trust);
  const labeled = { evidence_label: DRY_RUN, external_support_certified: false };
  if (provenance.blockers.length) return { ...labeled, quarantine: true,
    blocking_reasons: provenance.blockers, error: provenance.error };
  try {
    const { design, calibration } = provenance.artifacts;
    const scoped = { ...labeled, evidence_label: provenance.origin };
    const analysis = prepareAnalysis(provenance);
    if (analysis.blockers.length) return { ...scoped, quarantine: true, blocking_reasons: analysis.blockers };
    const blocks = analysis.blocks;
    if (blocks.length !== design.cn3?.independent_blocks) throw new Error("Frozen sample size not met");
    const typed = design.types;
    const idsI = typed?.internal_perturbations?.map(item => item.id) ?? [];
    const idsE = typed?.external_witnesses?.map(item => item.id) ?? [];
    const validTyping = idsI.length && idsE.length && new Set(idsI).size === idsI.length && new Set(idsE).size === idsE.length
      && idsI.every(id => typeof id === "string" && id && !idsE.includes(id))
      && idsE.every(id => typeof id === "string" && id)
      && typed.external_witnesses.every(item => item.origin === provenance.origin);
    const finite = certifyFiniteBridge(design.bridge_model);
    const rival = checkRivalSuite(blocks, design, calibration);
    const temporal = temporalChecks(blocks, design);
    const alphaFamily = design.alpha / 4;
    const cn3Blocks = blocks.map(block => ({ ...block, arms: block.arms.filter(arm => ARMS.includes(arm.name)) }));
    const cn3 = evaluateCn3(cn3Blocks, { ...design, alpha: alphaFamily });
    const pulse = matchedPulse(blocks, design, alphaFamily);
    const assignment = assignmentChecks(blocks, design, alphaFamily);
    const blockers = [
      ...validTyping ? [] : ["BLOCKED_TYPE_CONFUSION"],
      ...(finite.h1.ok && finite.h3.ok) ? [] : ["BLOCKED_BRIDGE_HYPOTHESES_UNVERIFIED"],
      ...(finite.h2.ok && finite.h2.roundedEstimatorMeetsBudget && finite.h4.ok) ? [] : ["BLOCKED_ESTIMATOR_UNVERIFIED"],
      ...temporal.pass ? [] : ["BLOCKED_TEMPORAL_DEPENDENCE_STRICT"],
      ...rival.blockers, ...cn3.blockers,
      ...analysis.boundRivals ? [] : ["BLOCKED_FROZEN_RIVAL_PREDICTION_MISMATCH"],
      ...pulse.pass ? [] : ["BLOCKED_BIDIRECTIONAL_ABLATION"],
      ...assignment.pass ? [] : ["BLOCKED_RANDOMIZED_BLOCK_RISK_OR_PERMUTATION"]
    ];
    let legacy;
    if (rival.strongest_rival && finite.h2.constants && INVARIANT_IDS.every(id => finite.h2.constants[id])) {
      const manifest = legacyAdapter(directory, design, blocks, rival.strongest_rival, finite, provenance);
      const diagnostics = analyzeManifest(manifest, { strict: true });
      const checks = foundationChecks(manifest, diagnostics, {
        internalDryRunHoldoutVerified: provenance.origin === DRY_RUN
      });
      const raw = [...new Set([...(diagnostics.blocking_reasons ?? []), ...Object.values(checks)
        .filter(check => !check.ok).map(check => check.status_if_failed)])];
      legacy = {
        technical_blockers: raw, raw_v30_verdict: diagnostics.verdict,
        raw_v31_verdict: raw.length ? "BLOCKED_FOUNDATION_FIRST_GATES" : diagnostics.verdict,
        v30_validation_result: diagnostics.result, foundation_checks: checks,
        miller_madow: diagnostics.leakage_adjudication?.structural_leakage.mutual_information_decision,
        observed_affine_max: diagnostics.leakage_adjudication?.structural_leakage.affine_fit_qicn_prediction_from_observed_delta,
        durbin_watson: diagnostics.temporal_dependence_diagnostic?.durbin_watson,
        ordered_unit: "One sham outcome per independent matched block. Within-block dependence is handled separately."
      };
      blockers.push(...raw);
      if (diagnostics.result !== "PASS") blockers.push("BLOCKED_LEGACY_MANIFEST");
    } else blockers.push("BLOCKED_LEGACY_MANIFEST");
    return {
      ...scoped, campaign_id: provenance.campaignId, signed_chain_head_sha256: provenance.signed_chain_head_sha256,
      review_role_key_fingerprints: provenance.role_key_fingerprints,
      blocking_reasons: [...new Set(blockers)], evidence_origin_gate: "BLOCKED_EXTERNAL_INDEPENDENCE_UNVERIFIED",
      technical_pass: blockers.length === 0,
      verdict: blockers.length ? "BLOCKED_CAMPAIGN_TECHNICAL_GATES"
        : provenance.origin === DRY_RUN ? "TECHNICAL_GATES_CLEAR_INTERNAL_DRY_RUN" : "EXTERNAL_CANDIDATE_REQUIRES_INDEPENDENT_REVIEW",
      run_scope: "Finite pulse restriction and declared calibration channels; external construct identification remains pending",
      preregistration_sha256: provenance.artifactDigests.design,
      calibration_lineage: { ...provenance.artifacts.acquisition_lineage, status: "signed_declaration_verified" },
      ...(design.prefix_restriction_checks ? { finite_simulator_prefix_checks_declared: design.prefix_restriction_checks } : {}),
      alpha_allocation: { rival: alphaFamily, cn3: alphaFamily, pulse: alphaFamily, assignment_risk: alphaFamily,
        permutation_diagnostic: design.assignment_risk.permutation_alpha },
      legacy_v31_diagnostic: legacy, finite_bridge_certificate: finite,
      temporal, rival, cn3, matched_pulse: pulse, assignment_risk: assignment
    };
  } catch (error) {
    return { ...labeled, evidence_label: provenance.origin, quarantine: true,
      blocking_reasons: ["BLOCKED_CAMPAIGN_SCHEMA"], error: error.message };
  }
}

module.exports = { evaluateCampaign, blindCampaign };
