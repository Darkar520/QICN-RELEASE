"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { prepareFixture, pulseTrace } = require("../lib/campaign-fixture");
const { forecastCommitment } = require("../lib/campaign-v2-design");
const { blindCampaign } = require("../lib/external-campaign-kit");
const { DRY_RUN, TRUST_SCHEMA, FILES_V2, RECORD_TYPES, digestRecord, writePhaseRecord } =
  require("../lib/campaign-provenance");
const { loadJson, requireGate, saveJson, sha256 } = require("./common.cjs");

function draw(stream, i, j) {
  const value = Buffer.from(sha256([stream, i, j].join(":")), "hex").readUInt32BE();
  return 2 * value / 2 ** 32 - 1;
}

function simulatePulse(block, arm, i, design) {
  const pulse = design.pulse;
  const assigned = 2 * block.assigned_class - 1;
  const polarity = arm.name === "transplant" ? -assigned : arm.name.startsWith("erase") ? 0 : assigned;
  const trace = pulseTrace(polarity, {
    returnGain: arm.name === "feedback_off" ? 0 : pulse.return_gain,
    sensingGain: arm.name === "sensing_off" ? 0 : pulse.sensing_gain,
    amplitude: arm.name === "no_pulse" ? 0 : pulse.amplitude,
    plasticity: arm.plasticity === "on"
  });
  const phase = state => 0.5 + pulse.readout_phase_scale * state.theta;
  const feature = [phase(trace[2]), 0.5 + trace[1].world, 0.5 + trace[2].body,
    0.5 + trace[2].world, 0.5 + trace[3].body, 0.5 + trace[4].world, 0.5 + trace[7].retained + trace[7].learned];
  const f = feature.map((value, j) =>
    value + design.channels.feature_radii[j] * draw("joint-pulse-feature:" + arm.name, i, j));
  let residual = 0;
  const innovation = j => {
    residual = design.time_series.rho * residual
      + design.time_series.innovation_radius * draw("joint-pulse-sensor:" + arm.name, i, j);
    return residual;
  };
  for (let j = -32; j < 0; j++) innovation(j);
  const serial_observations = trace.map((state, j) => phase(state) + innovation(j));
  return { id: arm.id, f, z_op: serial_observations[design.time_series.score_step], serial_observations };
}

function prepareLegacyHarness(output, existingTemplate) {
  const seed = path.join(output, "legacy-design-fixture");
  let template = existingTemplate;
  if (!template) {
    fs.mkdirSync(seed);
    prepareFixture(seed);
    // The archived fixture supplies the fixed grammar and legacy calibration.
    // Pilot/holdout readings in the new bench are never loaded from this fixture.
    const names = ["design", "calibration", "predictions", "labels", "operational_panel", "leak_audit",
      "acquisition_lineage"];
    template = Object.fromEntries(names.map(name => [name, loadJson(seed, name)]));
  }

  function bind(parent, planned, context, keys, timestamps) {
    const directory = path.join(parent, "legacy");
    const view = path.join(path.dirname(parent), "legacy-blind-view");
    fs.mkdirSync(directory);
    const design = structuredClone(template.design);
    design.alpha = 0.025;
    design.alpha_allocation = Object.fromEntries(Object.entries(design.alpha_allocation).map(([name, value]) => [name, value / 2]));
    design.assignment_risk.permutation_alpha = design.alpha_allocation.permutation;
    design.evidence_label = context.origin;
    design.types.external_witnesses = design.types.external_witnesses.map(row => ({ ...row, origin: context.origin }));
    const calibration = structuredClone(template.calibration);
    const opaque = new Map();
    const labels = { salt: require("node:crypto").randomBytes(32).toString("hex"),
      blocks: template.labels.blocks.map((block, i) => {
        const scheduled = new Map(planned[i].arms.map(arm => [arm.name, arm.id]));
        return { ...block, arms: block.arms.map(arm => {
          const id = scheduled.get(arm.name);
          requireGate(typeof id === "string", "BLOCKED_JOINT_CUSTODY_LINK");
          opaque.set(arm.id, id);
          return { ...arm, id };
        }) };
      }) };
    const predictions = template.predictions.map(row => ({ ...row, id: opaque.get(row.id) }))
      .sort((a, b) => a.id.localeCompare(b.id));
    const schedule = predictions.map(({ id }) => ({ id, unit: design.channels.unit }));
    for (const rival of design.rival_ids) calibration.rivals[rival].forecast_sha256 = forecastCommitment(predictions, rival);
    for (const [name, artifact] of Object.entries({ design, calibration, predictions, schedule })) {
      saveJson(directory, name, artifact);
    }
    let freeze;
    let legacyTrust;
    const coreContext = { campaign_id: context.campaign_id, origin: context.origin };

    function acquire(raw, acquired) {
      const blocks = raw.blocks.map(block => new Set(block.arms.map(arm => arm.id)));
      requireGate(labels.blocks.every((block, i) => block.arms.every(arm => blocks[i].has(arm.id))),
        "BLOCKED_JOINT_CUSTODY_LINK");
      const observations_sealed = labels.blocks.flatMap((block, i) =>
        block.arms.map(arm => simulatePulse(block, arm, i, design))).sort((a, b) => a.id.localeCompare(b.id));
      const acquisition_lineage = {
        ...template.acquisition_lineage,
        kind: context.origin === DRY_RUN ? "separate_simulator_stream" : "independent_external_attested",
        acquisition_receipt_sha256: digestRecord(acquired.bench_physical_telemetry)
      };
      for (const [name, artifact] of Object.entries({
        observations_sealed, label_commitment: { label_sha256: digestRecord(labels) }, acquisition_lineage,
        operational_panel: template.operational_panel, leak_audit: template.leak_audit
      })) saveJson(directory, name, artifact);
    }

    function sign(stage) {
      if (stage === "score") {
        fs.mkdirSync(view);
        for (const name of [...FILES_V2.freeze, ...FILES_V2.acquisition, "freeze.record", "acquisition.record"]) {
          fs.copyFileSync(path.join(directory, name + ".json"), path.join(view, name + ".json"));
        }
        const blind = blindCampaign(view, legacyTrust);
        requireGate(blind.blockers.length === 0 && blind.receipt, "BLOCKED_BLIND_SCORING", blind.blockers);
        saveJson(directory, "blind_scores", blind.scores);
        saveJson(directory, "blind_receipt", blind.receipt);
      }
      if (stage === "unblind") saveJson(directory, "labels", labels);
      const review = stage === "review"
        ? { decision: "authorize_protocol_review", rationale: "Civil simulation protocol verification." } : undefined;
      const digest = writePhaseRecord(directory, stage, keys[stage].privateKey, coreContext, review, timestamps[stage]);
      if (stage === "freeze") {
        freeze = digest;
        legacyTrust = { schema: TRUST_SCHEMA, freeze_record_sha256: digest,
          role_public_keys: Object.fromEntries(RECORD_TYPES.map(role => [role,
            keys[role].publicKey.export({ type: "spki", format: "pem" })])) };
      }
      return digest;
    }
    return { acquire, sign, get freeze() { return freeze; } };
  }
  return { template, bind };
}

module.exports = { prepareLegacyHarness };
