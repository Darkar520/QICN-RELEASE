"use strict";

const crypto = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");
const { DRY_RUN, RECORD_TYPES, digestRecord } = require("../lib/campaign-provenance");
const { analyze, loadJson, fileDigest, requireGate, saveJson, sha256 } = require("./common.cjs");
const { STANDALONE, TRUST_SCHEMA, signStage, readChain, blindView, requireBlindView } = require("./custody.cjs");

const FLAGS = { evidence_label: "synthetic_dry_run", external_support_certified: false, external_holdout_used: false };
const CELL_KEYS = ["sham", "erase", "transplant", "sham_off", "erase_off", "off_target_switch", "intact_reference",
  "dwell", "r_fast", "r_slow"];
const IDENTIFIER = /^[0-9a-f]{32}$/;
const SLOT_MS = 3300;
const START = Date.UTC(2026, 10, 28);
const PKCS8_ED25519 = Buffer.from("302e020100300506032b657004220420", "hex");
const NO_ADVANTAGE = "NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL";
const LEAK = "BLOCKED_HOLDOUT_LEAK_OR_HORIZON_RESCALING";

function action(key, payload) {
  return analyze(key, payload, "opcion1_protocol.py");
}

function randomBytes(secret, ...pieces) {
  return crypto.createHmac("sha256", secret).update(JSON.stringify(pieces)).digest();
}

function opaque(secret, regime, scope, value) {
  return randomBytes(secret, regime, scope, value).subarray(0, 16).toString("hex");
}

function rolesFor(secret, regime) {
  return Object.fromEntries(RECORD_TYPES.map(role => [role, crypto.createPrivateKey({
    key: Buffer.concat([PKCS8_ED25519, randomBytes(secret, regime, "custodial-keys", role)]),
    format: "der", type: "pkcs8"
  })]));
}

function schedule(secret, regime, groups) {
  const idMap = new Map();
  const blocks = [];
  const opened = [];
  for (const group of groups) {
    const id = opaque(secret, regime, "block-id", group.id);
    const rows = CELL_KEYS.map(name => {
      const arm = opaque(secret, regime, "arm-id", group.arms[name]);
      idMap.set(group.arms[name], arm);
      return { name, id: arm };
    });
    rows.sort((a, b) => Buffer.compare(randomBytes(secret, regime, "execution-order", a.id),
      randomBytes(secret, regime, "execution-order", b.id)));
    blocks.push({ id, arm_ids: rows.map(row => row.id) });
    opened.push({ id, arms: Object.fromEntries(rows.map(row => [row.name, row.id])) });
  }
  requireGate(new Set(blocks.map(x => x.id)).size === groups.length
    && new Set(idMap.values()).size === idMap.size, "BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER");
  for (const name of CELL_KEYS) {
    const indexes = new Set(opened.map((row, i) => blocks[i].arm_ids.indexOf(row.arms[name])));
    requireGate(indexes.size > 1, "BLOCKED_INTRA_BLOCK_ORDER_OR_ARM_TIME", name);
  }
  return { order: { ...FLAGS, blocks }, idMap,
    labels: { ...FLAGS, blocks: opened, salt: randomBytes(secret, regime, "labels-salt").toString("hex") } };
}

function fileMap(root) {
  return Object.fromEntries(fs.readdirSync(root, { recursive: true })
    .filter(name => fs.lstatSync(path.join(root, name)).isFile())
    .sort().map(name => [name.split(path.sep).join("/"), sha256(fs.readFileSync(path.join(root, name)))]));
}

function typedRows(rows, expected) {
  requireGate(Array.isArray(rows) && rows.length === expected && new Set(rows.map(row => row.id)).size === expected
    && rows.every(row => IDENTIFIER.test(row.id)), "BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER");
  return Object.fromEntries(rows.map(({ id, values }) => [id, values]));
}

function closedScore(root, trust) {
  requireBlindView(root);
  const blinded = readChain(root, trust, "acquisition", true);
  const { eb_extension_config: config, execution_order: order, opaque_forecasts: forecasts,
    bench_physical_telemetry: observed, independence_record: independence } = blinded.artifacts;
  requireGate(config.meter === "rms-12-samples-over-3-V" && config.samples === 12
    && config.number_of_arms === 10, "BLOCKED_PROTOCOL_DESIGN");
  requireGate(Object.keys(observed).length === 4 && Object.keys(forecasts).length === 4
    && forecasts.rows.every(row => Object.keys(row).length === 2)
    && observed.rows.every(row => Object.keys(row).length === 4), "BLOCKED_BLINDING_QUARANTINE");
  requireGate(digestRecord(order.blocks.map(block => block.id)) === independence.ordered_blocks_sha256
    && independence.method === "separate_simulator_units", "BLOCKED_INDEPENDENCE_RECORD");
  const ids = order.blocks.flatMap(row => row.arm_ids);
  const forecast = typedRows(forecasts.rows, ids.length);
  const readings = typedRows(observed.rows, ids.length);
  let previous = blinded.chronology.freeze.time;
  for (const [i, row] of observed.rows.entries()) {
    const begin = Date.parse(row.start);
    const end = Date.parse(row.end);
    requireGate(row.id === ids[i] && Object.hasOwn(forecast, row.id) && begin > previous
      && end === begin + SLOT_MS - 1 && end < blinded.chronology.acquisition.time,
    "BLOCKED_INTRA_BLOCK_ORDER_OR_ARM_TIME");
    previous = end;
  }
  const numeric = action("score", { forecast, observed: readings });
  return { ...FLAGS, acquisition_sha256: blinded.chronology.acquisition.signed_record_sha256, scores: numeric };
}

function reviewBundle(directory, trust, blind, actualPhysical, programs) {
  const bundle = readChain(directory, trust, "unblind");
  const { artifacts } = bundle;
  const stage = artifacts.calibration_4b_plan;
  requireGate(digestRecord(programs) === digestRecord(stage.programs)
    && digestRecord(artifacts.opened_assignment) === artifacts.label_commitment.assignment_sha256
    && digestRecord(actualPhysical) === artifacts.independence_record.physical_receipt_sha256
    && digestRecord(artifacts.opaque_scores) === digestRecord(closedScore(blind, trust)),
  "BLOCKED_PROTOCOL_SIGNED_REPLAY");
  const fit = artifacts.memory_rival_fit;
  const plan = stage.plan;
  requireGate(digestRecord(fit) === artifacts.label_commitment.fit_record_sha256
    && digestRecord(artifacts.opaque_forecasts) === artifacts.label_commitment.forecast_sha256, LEAK);
  return action("review", { phase: { regime: stage.regime, plan, fit },
    scored: artifacts.opaque_scores.scores, groups: artifacts.opened_assignment.blocks,
    physical: { ...actualPhysical, independence_receipt: bundle.digests.independence_record } });
}

function conduct(directory, secret, data) {
  const { regime, model, fit, plan, certificate, programs } = data;
  fs.mkdirSync(directory);
  const sealed = path.join(directory, "bundle");
  const blind = path.join(directory, "blind-view");
  fs.mkdirSync(sealed);
  const ready = action("forecast", { regime, model, fit, n_frozen: plan.n_frozen });
  const { order, idMap, labels } = schedule(secret, regime, ready.groups);
  const forecasts = { ...FLAGS, rows: Object.entries(ready.forecasts).map(([id, values]) => ({ id: idMap.get(id), values }))
    .sort((a, b) => a.id.localeCompare(b.id)) };
  const records = {
    eb_extension_config: { ...FLAGS, meter: "rms-12-samples-over-3-V", samples: 12, number_of_arms: 10 },
    calibration_4b_plan: { ...FLAGS, regime, plan, programs },
    plant_uncertainty_cert: certificate, execution_order: order, opaque_forecasts: forecasts,
    label_commitment: { ...FLAGS, assignment_sha256: digestRecord(labels), fit_record_sha256: digestRecord(fit),
      forecast_sha256: digestRecord(forecasts) },
    memory_rival_fit: fit
  };
  for (const [key, value] of Object.entries(records)) saveJson(sealed, key, value);
  const keys = rolesFor(secret, regime);
  const after = START + order.blocks.length * CELL_KEYS.length * SLOT_MS + 1000;
  const times = [START, after, after + 1000, after + 2000, after + 3000];
  const sign = role => signStage(sealed, role, keys[role],
    { campaign_id: opaque(secret, regime, "campaign-id", "v1"), mode: STANDALONE, origin: DRY_RUN },
    new Date(times[RECORD_TYPES.indexOf(role)]).toISOString());
  const trust = { schema: TRUST_SCHEMA, freeze_record_sha256: sign("freeze"), legacy_freeze_sha256: null,
    role_public_keys: Object.fromEntries(RECORD_TYPES.map(role => [role,
      crypto.createPublicKey(keys[role]).export({ type: "spki", format: "pem" })])) };
  saveJson(directory, "trust", trust);
  readChain(sealed, trust, "freeze");

  const raw = action("acquire", { regime, model, n_frozen: plan.n_frozen });
  const hiddenMeasures = new Map(Object.entries(raw.measurements).map(([key, value]) => [idMap.get(key), value]));
  const physical = { ...raw.physical, per_block: raw.physical.per_block.map((x, i) => ({ ...x, id: order.blocks[i].id })) };
  requireGate(hiddenMeasures.size === idMap.size && physical.per_block.length === order.blocks.length,
    "BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER");
  const starting = index => START + 1 + SLOT_MS * index;
  const ordered = order.blocks.flatMap(row => row.arm_ids);
  const acquisition = { ...FLAGS, rows: ordered.map((id, i) => ({
    id, values: hiddenMeasures.get(id), start: new Date(starting(i)).toISOString(),
    end: new Date(starting(i) + SLOT_MS - 1).toISOString()
  })) };
  saveJson(sealed, "bench_physical_telemetry", acquisition);
  saveJson(sealed, "independence_record", { ...FLAGS, method: "separate_simulator_units",
    ordered_blocks_sha256: digestRecord(order.blocks.map(block => block.id)),
    physical_receipt_sha256: digestRecord(physical) });
  sign("acquisition");
  blindView(sealed, blind);
  requireGate(!fs.existsSync(path.join(sealed, "opened_assignment.json")), "BLOCKED_BLINDING_QUARANTINE");
  saveJson(sealed, "opaque_scores", closedScore(blind, trust));
  sign("score");
  saveJson(sealed, "opened_assignment", labels);
  sign("unblind");
  saveJson(directory, "physical-receipt", physical);
  const finding = reviewBundle(sealed, trust, blind, physical, programs);
  saveJson(directory, "result", finding);
  saveJson(sealed, "review_decision", { ...FLAGS, verdict: finding.verdict, result_sha256: fileDigest(directory, "result") });
  const head = sign("review");
  requireGate(readChain(sealed, trust).signed_chain_head_sha256 === head, "BLOCKED_PROTOCOL_SIGNED_REPLAY");
  return { verdict: finding.verdict, raw_ranking: finding.raw_ranking, homotopy: finding.homotopy_classification,
    n: finding.n_frozen, result_sha256: fileDigest(directory, "result"), signed_chain_head_sha256: head };
}

function scientificNegative(directory, programs, regime) {
  const sealed = path.join(directory, "bundle");
  const trust = loadJson(directory, "trust");
  const actualPhysical = loadJson(directory, "physical-receipt");
  const finding = reviewBundle(sealed, trust, path.join(directory, "blind-view"), actualPhysical, programs);
  const review = readChain(sealed, trust).artifacts.review_decision;
  requireGate(review.result_sha256 === fileDigest(directory, "result")
    && digestRecord(finding) === digestRecord(loadJson(directory, "result")), "BLOCKED_PROTOCOL_SIGNED_REPLAY");
  requireGate(finding.verdict === NO_ADVANTAGE
    && (regime !== "C1" || finding.rivals_matching_or_exceeding.some(name => name === "R_leaky_free" || name === "R_gated_contractive")),
  "BLOCKED_PROTOCOL_CONTROL_FAILED", { regime, reason: finding.verdict, ranking: finding.raw_ranking });
  return { regime, verdict: finding.verdict, raw_ranking: finding.raw_ranking,
    rivals: finding.rivals_matching_or_exceeding, ...FLAGS };
}

module.exports = { action, conduct, fileMap, scientificNegative };
