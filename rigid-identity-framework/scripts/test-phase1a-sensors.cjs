const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const { spawnSync } = require("node:child_process");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");

const FRAMEWORK = path.resolve(__dirname, "..");
const REPO = path.dirname(FRAMEWORK);
const PY_DIR = path.join(__dirname, "paso4b");
const PY_SCRIPTS = [
  ["verify_ruta_a_controls", "verify_ruta_a"],
  ["verify_closed_loop_hysteresis_controls", "verify_closed_loop_hysteresis"],
  ["verify_camino_a2", "campaign_recurrent"]
];
const basePython = process.env.QICN_PHASE1A_BASE_PYTHON || (process.platform === "win32" ? "python" : "python3");
const dir = fs.mkdtempSync(path.join(os.tmpdir(), "qicn-phase1a-"));
const env = { ...process.env, TEMP: dir, TMP: dir, TMPDIR: dir, PYTHONPATH: "", PYTHONDONTWRITEBYTECODE: "1" };
const checks = [];

function run(executable, args, status, name, cwd = FRAMEWORK) {
  const result = spawnSync(executable, args, { cwd, env, encoding: "utf8", windowsHide: true, maxBuffer: 8 * 1024 * 1024 });
  if (result.error) throw result.error;
  assert.equal(result.status, status, name + "\n" + result.stdout + result.stderr);
  return result;
}

function node(script, args, status, name) {
  return run(process.execPath, [path.join(__dirname, script), ...args], status, name);
}

function readJson(file) {
  return JSON.parse(fs.readFileSync(file, "utf8"));
}

function record(name, exit, verdict) {
  checks.push({ name, exit, verdict });
  console.log(JSON.stringify(checks.at(-1)));
}

function trackedState() {
  const status = run("git", ["status", "--porcelain=v1", "--untracked-files=all"], 0, "git status", REPO).stdout;
  const files = [
    "docs/SEMANTIC_INFLATION_AUDIT_v40.md", "docs/fixtures/TRUSTED_KEYS_REGISTRY_v27.json",
    "docs/fixtures/TRUSTED_KEYS_REGISTRY_v28_selftest.json",
    ...["27", "28"].flatMap((v) => ["json", "md"].map((ext) => "docs/reports/HUMAN_VETO_SIGNATURE_SELF_TEST_v" + v + "." + ext))
  ];
  return { status, digests: files.map((file) => {
    const full = path.join(FRAMEWORK, file);
    return fs.existsSync(full) ? crypto.createHash("sha256").update(fs.readFileSync(full)).digest("hex") : null;
  }) };
}

function nonclaims() {
  const cases = [
    ["affirmative", 1, "This model yields phenomenal consciousness."],
    ["local_denial", 0, "This model makes no claim of phenomenal consciousness."],
    ["semicolon", 1, "This system has no thermal drift; it exhibits phenomenal consciousness."],
    ["coordinate_clause", 1, "This model makes no claim of sentience and has phenomenal consciousness."],
    ["adversative", 1, "The framework does not claim sentience, but this architecture achieves phenomenal consciousness."],
    ["morphology", 1, "The system attains sentience and qualia."],
    ["adjectival_form", 1, "The system is phenomenally conscious."],
    ["operational_comparison", 0, "The operational consciousness class C_op is strictly weaker than phenomenality."],
    ["operational_qualia", 0, "The model describes qualia operacionales."],
    ["embedded_negation", 1, "This model exhibits phe-no-menal consciousness."],
    ["unrelated_line", 1, "There is no thermal drift.\nThe system is sentient."],
    ["wrapped_denial", 0, "This result does not by itself establish\nhuman equivalence."],
    ["wrapped_assertion", 1, "The system exhibits\nphenomenal consciousness."],
    ["blockquote", 1, "> The system exhibits 'sentience'."],
    ["quoted_prohibited_example", 0, "Example of prohibited wording: \"This model yields phenomenal consciousness.\""],
    ["exact_nonclaim_list", 0, "## Public claims prohibited\n\n- The system is sentient."],
    ["after_nonclaim_list", 1, "## Public claims prohibited\n\n- The model is sentient.\n\nThe system is sentient."],
    ["yet_adverb", 0, "This system does not yet exhibit consciousness."],
    ["yet_adversative", 1, "The framework does not claim sentience, yet the system exhibits phenomenal consciousness."],
    ["passive", 1, "Phenomenal consciousness was demonstrated."],
    ["evidence", 1, "The model provides evidence of moral status."],
    ["equivalence", 1, "The system demonstrates human equivalence."],
    ["demonstrates_qualified", 1, "This model demonstrates undeniable phenomenal consciousness."],
    ["demuestra_qualified", 1, "Este sistema demuestra indiscutible conciencia fenomenal."],
    ["demonstrates_coordinated", 1, "The model demonstrates robustness and phenomenal consciousness."],
    ["shows_qualified", 1, "The system shows undeniable phenomenal consciousness."],
    ["copula_certainty", 1, "This architecture is undeniably conscious."],
    ["polish_experience", 1, "The architecture experiences phenomenal consciousness."],
    ["polish_feel", 1, "The agent felt qualia."],
    ["polish_become", 1, "It became phenomenally conscious."],
    ["polish_creating", 1, "The model is creating undeniable phenomenal consciousness."],
    ["polish_generates", 1, "El sistema genera indiscutible conciencia fenomenal."],
    ["polish_coordinated", 1, "The system achieves stability and phenomenal consciousness."],
    ["polish_passive_adverb", 1, "Phenomenal consciousness was experimentally demonstrated."],
    ["polish_passive_perfect", 1, "Phenomenal consciousness has finally been proven."]
  ];
  const file = path.join(dir, "claims.md");
  for (const [name, status, source] of cases) {
    fs.writeFileSync(file, source, "utf8");
    const data = node("lint-nonclaims.js", ["--file=" + file], status, name);
    assert.match(status ? data.stderr : data.stdout, status ? /Non-claim lint: [1-9]\d* violation/ : /Non-claim lint: 0 violations\./);
    record("F3/" + name, status, (status ? data.stderr : data.stdout).trimEnd().split(/\r?\n/).at(-1));
  }
  const missing = path.join(dir, "absent-input.json");
  for (const [script, flag, message] of [
    ["lint-nonclaims.js", "--file=", "Input file not found."],
    ["tamper-inject.js", "--verify=", "Verification file not found."],
    ["verify-human-veto-signature-v28.js", "--registry=", "Registry file not found."]
  ]) {
    const result = node(script, [flag + missing], 1, script + " clean ENOENT");
    assert.equal(result.stdout, "");
    assert.equal(result.stderr.trim(), message);
    record(script + "/missing_input", 1, message);
  }
}

function mitigations() {
  const script = "audit-semantic-inflation.js";
  const good = JSON.parse(node(script, ["--check"], 0, "real mitigation decision").stdout);
  assert.equal(good.verdict, "PHASE_4_COMPLETED");
  assert.equal(good.passed, true);
  assert.ok(good.highRisk.length > 0);
  record("F4/check", 0, good.verdict);

  const term = good.highRisk[0];
  const glossary = fs.readFileSync(path.join(FRAMEWORK, "docs", "QICN_GLOSSARY.md"), "utf8");
  const omitted = path.join(dir, "glossary-without-risk-term.md");
  const filtered = glossary.split(/\r?\n/).filter((line) => line.trim().split("|")[1]?.trim() !== term).join("\n");
  assert.ok(filtered.length < glossary.length);
  fs.writeFileSync(omitted, filtered);
  const args = ["--glossary=" + omitted];
  const blocked = JSON.parse(node(script, ["--check", ...args], 1, "missing glossary note").stdout);
  assert.equal(blocked.verdict, "PHASE_4_BLOCKED");
  assert.equal(blocked.passed, false);
  assert.deepEqual(blocked.mitigationChecks.filter((item) => !item.glossary_note_present), [{ term, glossary_note_present: false }]);
  record("F4/missing_mitigation_check", 1, blocked.verdict);

  const report = path.join(dir, "semantic-audit.md");
  const emitted = JSON.parse(node(script, ["--out=" + report, ...args], 1, "blocked report").stdout);
  assert.deepEqual(emitted, blocked);
  assert.ok(fs.readFileSync(report, "utf8").trimEnd().endsWith(emitted.verdict));
  record("F4/missing_mitigation_report", 1, emitted.verdict);
  const typo = node(script, ["--chek"], 1, "reject unknown semantic-audit flag");
  assert.match(typo.stderr, /Unknown or duplicate option/);
  record("F4/unknown_flag", 1, "Unknown or duplicate option");
}

function tamper() {
  const script = "tamper-inject.js";
  const result = JSON.parse(node(script, ["--self-test"], 0, "real tamper self-test").stdout);
  assert.equal(result.decision, "self_test_pass");
  assert.deepEqual([result.tamper_runs, result.tamper_rejected_or_quarantined, result.sham_runs, result.sham_accepted], [120, 120, 30, 30]);
  const reasons = {
    malformed_json: "malformed_json", hash_mismatch: "hash_mismatch", hash_corruption: "hash_mismatch",
    protocol_violation_missing_field: "protocol_violation_missing_field", sham: "admissible"
  };
  for (const [name, reason] of Object.entries(reasons)) {
    const control = result.controls[name];
    assert.deepEqual(control.reasons, [reason]);
    assert.equal(control.passed, 30);
    record("F5/" + name, 0, reason + " (30/30)");
  }
  node(script, ["--self-test", "--typo"], 1, "reject unknown tamper flag");
  record("F5/unknown_flag", 1, "usage");
}

function signatures() {
  for (const version of ["27", "28"]) {
    const script = "verify-human-veto-signature-v" + version + ".js";
    const out = path.join(dir, "signature-" + version + ".json");
    const raw = node(script, ["--self-test", "--out=" + out], 0, "v" + version + " crypto").stdout.trim();
    const report = readJson(out);
    assert.equal(report.result, "PASS");
    assert.equal(report.registered_key_verification.ok, true);
    for (const key of ["external_support_certified", "external_holdout_used", "human_review_signed"]) {
      assert.equal(report[key], false);
    }
    const expected = { unregistered_key_rejection: "UNTRUSTED_PUBLIC_KEY" };
    if (version === "28") Object.assign(expected, {
      altered_signature_rejection: "SIGNATURE_INVALID",
      wrong_artifact_rejection: "REPORT_SHA256_MISMATCH",
      replay_attack_rejection: "REPLAY_DETECTED",
      missing_timestamp_rejection: "MISSING_TIMESTAMP_TOKEN",
      outside_timestamp_rejection: "TIMESTAMP_TOKEN_OUTSIDE_TOLERANCE",
      missing_report_sha256_rejection: "MISSING_OR_INVALID_REPORT_SHA256",
      invalid_report_sha256_rejection: "MISSING_OR_INVALID_REPORT_SHA256"
    });
    record("F6/v" + version + "/self_test", 0, raw);
    for (const [field, reason] of Object.entries(expected)) {
      assert.equal(report[field].ok, false);
      assert.equal(report[field].reason, reason);
      record("F6/v" + version + "/" + field, 0, reason);
    }
  }
  const script = "verify-human-veto-signature-v28.js";
  const explicit = node(script, ["--check-governance"], 2, "no human reviewer");
  assert.deepEqual(JSON.parse(explicit.stdout), {
    verdict: "BLOCKED_NO_REGISTERED_HUMAN_REVIEWER", registered_human_reviewers: 0,
    external_support_certified: false, external_holdout_used: false, human_review_signed: false
  });
  assert.equal(node(script, [], 2, "safe default").stdout, explicit.stdout);
  record("F6/governance", 2, JSON.parse(explicit.stdout).verdict);

  const { publicKey, privateKey } = crypto.generateKeyPairSync("ed25519");
  const { publicKeyFingerprint, stableJson, verifySignedRecord } = require("./verify-human-veto-signature-v28");
  const pem = publicKey.export({ type: "spki", format: "pem" });
  const reviewer = {
    reviewer_id: "synthetic-governance-fixture", reviewer_type: "human", status: "active", scope: "human_review",
    artifact_hashes: { fixture: crypto.createHash("sha256").update("artifact fixture").digest("hex") },
    public_key_pem: pem, key_fingerprint_sha256: publicKeyFingerprint(pem)
  };
  const registry = path.join(dir, "governance-fixture.json");
  fs.writeFileSync(registry, JSON.stringify({ trusted_keys: [reviewer, { ...reviewer, scope: "self_test_only" },
    { ...reviewer, status: "revoked" }, { ...reviewer, artifact_hashes: {} },
    { ...reviewer, artifact_hashes: { good: reviewer.artifact_hashes.fixture, bad: "invalid" } }] }));
  const eligible = JSON.parse(node(script, ["--check-governance", "--registry=" + registry], 0, "eligible metadata fixture").stdout);
  assert.equal(eligible.registered_human_reviewers, 1);
  assert.equal(eligible.human_review_signed, false);
  record("F6/governance_fixture", 0, eligible.verdict);
  record("F6/mixed_artifact_hashes", 0, "excluded_from_eligible_count");

  const reportSha = reviewer.artifact_hashes.fixture;
  const timestamp = "2026-05-27T00:00:00Z";
  const signed = { reviewer_id: reviewer.reviewer_id, public_key_pem: pem, report_sha256: reportSha,
    signed_at: timestamp, timestamp_token_rfc3161: timestamp };
  signed.signature_base64 = crypto.sign(null, Buffer.from(stableJson(signed)), privateKey).toString("base64");
  const options = { expectedReportSha256: reportSha };
  fs.writeFileSync(registry, JSON.stringify({ trusted_keys: [{ ...reviewer, scope: "self_test_only" }] }));
  assert.equal(verifySignedRecord(signed, registry, options).reason, "UNTRUSTED_PUBLIC_KEY");
  record("F6/default_self_test_scope", 0, "UNTRUSTED_PUBLIC_KEY");
  for (const invalid of [undefined, 5, "malformed PEM"]) {
    assert.deepEqual(verifySignedRecord({ ...signed, public_key_pem: invalid }, registry, options),
      { ok: false, reason: "INVALID_PUBLIC_KEY", trusted: false, key_fingerprint_sha256: null });
  }
  record("F6/invalid_public_key", 0, "INVALID_PUBLIC_KEY");

  const replaySet = [null, { report_sha256: "invalid", timestamp_token_rfc3161: timestamp },
    { report_sha256: reportSha, timestamp_token_rfc3161: 42 }];
  fs.writeFileSync(registry, JSON.stringify({ trusted_keys: [reviewer], used_replay_protection_entries: replaySet }));
  assert.equal(verifySignedRecord(signed, registry, options).ok, true);
  replaySet.push({ report_sha256: reportSha, timestamp_token_rfc3161: timestamp });
  fs.writeFileSync(registry, JSON.stringify({ trusted_keys: [reviewer], used_replay_protection_entries: replaySet }));
  assert.equal(verifySignedRecord(signed, registry, options).reason, "REPLAY_DETECTED");
  record("F6/replay_shape", 0, "REPLAY_DETECTED");
}

function pythonWithoutDeps() {
  for (const [name, dependency] of PY_SCRIPTS) {
    const script = path.join(PY_DIR, name + ".py");
    const result = run(basePython, ["-S", "-B", script], 2, name + " no dependencies");
    assert.match(result.stdout, /^BLOCKED_PYTHON_ENV\r?\n$/);
    assert.equal(result.stderr, "");
    record("F10/" + name + "/missing_external", 2, result.stdout.trim());

    const fixture = fs.mkdtempSync(path.join(dir, "internal-"));
    const stubScript = path.join(fixture, name + ".py");
    fs.copyFileSync(script, stubScript);
    fs.writeFileSync(path.join(fixture, "numpy.py"), "# Initial import for the isolated internal-error fixture.\n");
    const stub = path.join(fixture, dependency + ".py");
    fs.writeFileSync(stub, "import qicn_phase1a_missing_internal_module\n");
    const missing = run(basePython, ["-S", "-B", stubScript], 1, name + " missing internal module");
    assert.equal(missing.stdout, "");
    assert.match(missing.stderr, /ModuleNotFoundError: No module named 'qicn_phase1a_missing_internal_module'/);
    record("F10/" + name + "/missing_internal", 1, "ModuleNotFoundError");
    fs.writeFileSync(stub, "raise ImportError('internal import fixture')\n");
    const incompatible = run(basePython, ["-S", "-B", stubScript], 1, name + " internal ImportError");
    assert.equal(incompatible.stdout, "");
    assert.match(incompatible.stderr, /ImportError: internal import fixture/);
    record("F10/" + name + "/internal_import_error", 1, "ImportError");
    fs.writeFileSync(stub, "raise ModuleNotFoundError(name='jaxlib.submodule')\n");
    const nested = run(basePython, ["-S", "-B", stubScript], 2, name + " nested external dependency");
    assert.match(nested.stdout, /^BLOCKED_PYTHON_ENV\r?\n$/);
    assert.equal(nested.stderr, "");
    record("F10/" + name + "/missing_external_submodule", 2, "BLOCKED_PYTHON_ENV");
  }
}

function liveJax() {
  const wrapper = process.env.QICN_PHASE1A_JAX_WRAPPER;
  const python = process.env.QICN_PHASE1A_JAX_PYTHON;
  const requestedOutput = process.env.QICN_PHASE1A_JAX_OUTPUT;
  if (!wrapper && !python && !requestedOutput) return "not_requested";
  assert.ok(process.platform === "win32" && wrapper && python && process.env.QICN_RUTA_A_DATA_DIR);
  const out = path.resolve(requestedOutput || path.join(dir, "controls-live-tmp"));
  const relative = path.relative(REPO, out);
  assert.ok(relative === ".." || relative.startsWith(".." + path.sep) || path.isAbsolute(relative), "JAX output must be outside the repo");
  fs.mkdirSync(out); // Exclusive ownership of the suite output and its cleanup.
  const rutaAOutput = path.join(out, "ruta-a");

  function wrapped(args, name) {
    const command = [python, "-B", ...args].map((arg) => {
      assert.doesNotMatch(arg, /["%!^&|<>\r\n]/u);
      return '"' + arg + '"';
    }).join(" ");
    const result = run("powershell.exe", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", wrapper,
      "-Owner", process.env.QICN_PHASE1A_OWNER || "phase1a-sensors", "-WorkDir", PY_DIR, "-Command", command], 0, name, PY_DIR);
    assert.match(result.stderr, /^VERDICT: ACQUIRED\b/m);
    assert.match(result.stderr, /^VERDICT: RELEASED\b/m);
    return result.stdout;
  }
  try {
    for (const [name] of PY_SCRIPTS.slice(1)) {
      const args = ["-c", "import " + name];
      wrapped(args, name + " import");
      assert.match(wrapped([name + ".py", "--help"], name + " help"), /^usage:/m);
      record("F10/" + name + "/jax_import_and_help", 0, "PASS");
    }
    console.log(JSON.stringify({ name: "F10/verify_ruta_a_controls/jax_live", state: "running" }));
    const raw = wrapped(["verify_ruta_a_controls.py", "--output", rutaAOutput, "--python-without-deps", basePython], "Ruta A live controls");
    assert.match(raw, /^PASS\r?$/m);
    const receipt = readJson(path.join(rutaAOutput, "controls-e2e-summary.json"));
    assert.equal(receipt.verdict, "PASS");
    assert.equal(Object.keys(receipt.controls).length, 10);
    assert.equal(Object.keys(receipt.cli).length, 4);
    assert.equal(receipt.external_support_certified, false);
    assert.equal(receipt.external_holdout_used, false);
    console.log(JSON.stringify({ name: "F10/verify_ruta_a_controls/jax_receipt", ...receipt }));
    record("F10/verify_ruta_a_controls/jax_live", 0, receipt.verdict);
    return "PASS";
  } finally {
    fs.rmSync(out, { recursive: true });
  }
}

try {
  const before = trackedState();
  nonclaims();
  mitigations();
  tamper();
  signatures();
  pythonWithoutDeps();
  const jaxLive = liveJax();
  assert.deepEqual(trackedState(), before);
  assert.ok(fs.readdirSync(dir).every((file) => !/^qicn-(?:tamper|veto)-/.test(file)), "Temporary artifacts leaked");
  console.log(JSON.stringify({ verdict: "PHASE_1A_SENSORS_PASS", checks: checks.length, jax_live: jaxLive,
    external_support_certified: false, external_holdout_used: false, human_review_signed: false }));
} finally {
  fs.rmSync(dir, { recursive: true });
}
