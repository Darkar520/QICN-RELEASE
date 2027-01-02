"use strict";

const POLICY_BOUNDARY = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false · internal_synthetic_controlled_experiment";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const {
  REPO, FRAMEWORK, BOUNDARY, run, withTemporaryDirectory, sha256, normalizedMatch
} = require("./lib/phase1b-runtime.cjs");
const { INVENTORY } = require("./verify-conservation-postmerge.cjs");

const WORKFLOW = path.join(REPO, ".github", "workflows", "qicn-ci.yml");
const RECEIPTS = path.join(__dirname, "ci-public-receipts.cjs");
const JOBS = ["node-canon", "lean-formal", "python-controls", "ci-summary"];
const ACTIONS = ["checkout", "setup-node", "setup-python", "cache", "upload-artifact", "download-artifact"];
const MACHINE_PATH = new RegExp(String.raw`(?<![a-z0-9_])[ce]:[/\\]|`
  + ["iri" + "sp", "One" + "Drive", "/mn" + "t/", "QICN-" + "PRESERVACION", "QICN-" + "EXTERNAL-DATA"].join("|"), "iu");
let checks = 0;

function scalar(value) {
  const field = value.replace(/\s+# .*$/u, "");
  if (field === "{}") return {};
  if (field === "{ contents: read }" || field === "{ contents: write }") {
    return { contents: field.split(" ")[2] };
  }
  if (/^\[.*\]$/u.test(field)) return field.slice(1, -1).split(/,\s*/u).map(scalar);
  if (field.startsWith('"')) {
    const quoted = JSON.parse(field);
    assert.equal(typeof quoted, "string");
    return quoted;
  }
  if (/^(true|false|[0-9]+)$/u.test(field)) return JSON.parse(field);
  if (field.includes("${{")) return field;
  assert.match(field, /^[^"'[{&*!>|%@\x60\-\s].*$/u, "unsupported YAML scalar");
  assert.doesNotMatch(field, /:\s/u, "ambiguous YAML scalar");
  return field;
}

/** Parse the YAML subset used here: mappings, sequences of mappings, scalars,
 * inline lists and literal shell blocks. Reject unsupported or ambiguous forms. */
function parseWorkflow(text) {
  const lines = text.replace(/\r\n/gu, "\n").split("\n");
  let cursor = 0;
  const indentation = (line) => line.match(/^ */u)[0].length;
  const insignificant = (line) => /^\s*(?:#.*)?$/u.test(line);
  function skip() {
    while (cursor < lines.length && insignificant(lines[cursor])) cursor += 1;
  }
  function blockScalar(indent) {
    const body = [];
    while (cursor < lines.length && (lines[cursor].trim() === "" || indentation(lines[cursor]) > indent)) {
      const line = lines[cursor++];
      if (line.trim()) assert.ok(indentation(line) >= indent + 2, "invalid YAML block indentation");
      body.push(line.slice(indent + 2));
    }
    return body.join("\n");
  }
  function field(map, item, indent) {
    const match = /^([A-Za-z_][\w-]*):(?: |$)(.*)$/u.exec(item);
    assert.ok(match, "invalid YAML field: " + item);
    const [, key, value] = match;
    assert.ok(!Object.hasOwn(map, key) && key !== "__proto__", "duplicate or reserved YAML key: " + key);
    map[key] = value === "|" ? blockScalar(indent) : value ? scalar(value) : block(indent + 2);
  }
  function block(indent) {
    skip();
    assert.ok(cursor < lines.length && indentation(lines[cursor]) === indent, "missing or misindented YAML block");
    const sequence = lines[cursor].slice(indent).startsWith("- ");
    const value = sequence ? [] : {};
    while (cursor < lines.length && indentation(lines[cursor]) === indent) {
      const item = lines[cursor++].slice(indent);
      if (sequence) {
        assert.ok(item.startsWith("- "), "expected YAML sequence entry");
        const map = {};
        field(map, item.slice(2), indent + 2);
        skip();
        while (cursor < lines.length && indentation(lines[cursor]) === indent + 2) {
          field(map, lines[cursor++].slice(indent + 2), indent + 2);
          skip();
        }
        value.push(map);
      } else {
        field(value, item, indent);
      }
      skip();
    }
    return value;
  }
  const result = block(0);
  assert.equal(cursor, lines.length, "unparsed or misindented YAML content");
  return result;
}

function record(check, verdict = "PASS") {
  checks += 1;
  console.log(JSON.stringify({ check, verdict }));
}

function workflowContract(text) {
  const { jobs, permissions, on: events, ...header } = parseWorkflow(text);
  assert.equal(header.name, "QICN Public Verification CI");
  assert.deepEqual(permissions, {});
  assert.deepEqual(events.push.branches, ["main", "codex/**"]);
  assert.deepEqual(events.pull_request.branches, ["main"]);
  assert.deepEqual(Object.keys(events).sort(), ["pull_request", "push", "workflow_dispatch"]);
  assert.deepEqual(events.workflow_dispatch, {});
  assert.equal(header.concurrency["cancel-in-progress"], true);
  assert.match(header.concurrency.group, /github\.event\.pull_request\.number.*github\.ref/u);
  assert.equal(header.defaults.run.shell, "bash");
  assert.deepEqual(Object.keys(jobs), JOBS);
  assert.doesNotMatch(text, MACHINE_PATH);
  assert.doesNotMatch(text, /\.ps1\b|--resume\b/iu);

  const observed = [];
  const code = {};
  for (const [job, timeout] of JOBS.map((name, index) => [name, [30, 90, 30, 10][index]])) {
    const config = jobs[job];
    assert.equal(config["runs-on"], "ubuntu-24.04");
    assert.equal(config["timeout-minutes"], timeout);
    assert.deepEqual(config.permissions, { contents: "read" });
    assert.ok(config.steps.length);
    for (const step of config.steps) {
      assert.ok(Boolean(step.uses) !== Boolean(step.run));
      if (step.uses) {
        const match = /^actions\/([a-z-]+)@[0-9a-f]{40}$/u.exec(step.uses);
        assert.ok(match && ACTIONS.includes(match[1]), "unexpected or unpinned action");
        observed.push(match[1]);
        if (match[1] === "checkout") {
          assert.equal(step.with["persist-credentials"], false);
          assert.equal(step.with["fetch-depth"], job === "node-canon" ? 0 : 1);
        }
        if (match[1] === "upload-artifact") {
          assert.equal(step.with["retention-days"], 14);
          assert.equal(step.with["if-no-files-found"], "error");
        }
      }
    }
    code[job] = config.steps.filter((step) => step.run).map((step) => step.run).join("\n");
  }
  assert.deepEqual([...new Set(observed)].sort(), [...ACTIONS].sort());
  assert.equal((text.match(/^\s*(?:- )?uses: actions\/[a-z-]+@[a-f0-9]{40} # v\d+\.\d+\.\d+$/gmu) || []).length,
    observed.length);
  assert.equal(jobs["node-canon"].env.QICN_GOVERNANCE_BLINDED, "true");
  for (const command of [
    "node scripts/verify-canonical-integrity.cjs", "node scripts/verify-claim-registry.cjs",
    "node scripts/verify-canonical-release.cjs", "node scripts/audit-public-release-reproducibility.cjs",
    "npm run verify:release", "npm run verify:conservation:postmerge", "npm run test:phase1a",
    "npm run test:phase1b", "npm run test:phase1d", "npm run test:phase2a", "npm run test:fasem:lote1",
    "npm run test:fasem:lote2",
    "npm run test:fasem:lote3",
    "npm run test:fasem:lote4", "npm run test:p0ab", "npm run test:p0cd", "npm run test:p1:paper1-basecore",
    "verify:policy:strict",
    'test "$policy_exit" -eq 2', 'git status --short', "ci-public-receipts.cjs node-canon"
  ]) assert.ok(code["node-canon"].includes(command), command);
  const cache = jobs["lean-formal"].steps.find((step) => step.uses?.startsWith("actions/cache@"));
  assert.equal(cache.with.path, "${{ runner.temp }}/qicn-lean-packages");
  assert.match(cache.with.key, /qicn-mathlib.*hashFiles.*lean-toolchain.*lakefile\.toml.*lake-manifest\.json/u);
  assert.ok(!Object.hasOwn(cache.with, "restore-keys"));
  assert.match(code["lean-formal"], /packages="\$RUNNER_TEMP\/qicn-lean-packages"/u);
  for (const fragment of [
    '--prepare-packages-dir "$packages"', '--packages-dir "$packages"',
    'QICN_P234_SUMMARY="$RUNNER_TEMP/lean-ci-receipts/summary.json" npm run test:p2-p3-p4',
    'QICN_VETAS_SUMMARY="$RUNNER_TEMP/lean-ci-receipts/summary.json" npm run --silent test:veta2-veta3 | tee "$receipts/vetas.json"',
    'QICN_VETA1_SUMMARY="$RUNNER_TEMP/lean-ci-receipts/summary.json" npm run --silent test:veta1 | tee "$receipts/veta1.json"',
    'QICN_VETA4_SUMMARY="$RUNNER_TEMP/lean-ci-receipts/summary.json" npm run --silent test:veta4 | tee "$receipts/veta4.json"',
    'QICN_VETA5_SUMMARY="$RUNNER_TEMP/lean-ci-receipts/summary.json" npm run --silent test:veta5 | tee "$receipts/veta5.json"',
    'QICN_VETA6_SUMMARY="$RUNNER_TEMP/lean-ci-receipts/summary.json" npm run --silent test:veta6 | tee "$receipts/veta6.json"',
    '--receipt-dir "$RUNNER_TEMP/lean-ci-receipts" --kernel-only', "npm run test:phase1c", "verify:lean:coverage", "sha256sum --check"
  ]) assert.ok(code["lean-formal"].includes(fragment), fragment);
  for (const fragment of [
    "verify_ruta_a_controls.py --profile public", "--only-binary=:all:", "test_proximal_phase2a.py",
    '"$venv_python" -B scripts/paso4b/test_multivariable_stop_m1.py',
    '"$venv_python" -B scripts/paso4b/test_interpretability_m2.py',
    '"$venv_python" -B scripts/paso4b/test_wiping_out_identifiability_m4.py',
    '"$venv_python" -B scripts/paso4b/test_p0_ab_foundations.py',
    '"$venv_python" -B scripts/paso4b/test_p0_cd_foundations.py',
    '"$venv_python" -B scripts/paso4b/test_p1_paper1_basecore.py',
    '"$venv_python" -B scripts/paso4b/test_infimum_coverage.py',
    '"$venv_python" -B scripts/paso4b/test_sigma1_emergence.py',
    'QICN_LOTE_PYTHON="$venv_python" npm run test:lote-ab:validation-sigma1',
    '"$venv_python" -B scripts/paso4b/test_paper4_paper10_validation.py',
    'QICN_LOTE_PYTHON="$venv_python" npm run test:paper4-paper10',
    '"$venv_python" -B scripts/paso4b/test_p2_p3_p4_complete.py',
    'QICN_LOTE_PYTHON="$venv_python" npm run test:p2-p3-p4',
    "verify_camino_a2.py test_p0_ab_foundations.py test_p0_cd_foundations.py test_p1_paper1_basecore.py test_infimum_coverage.py test_sigma1_emergence.py test_paper4_paper10_validation.py test_p2_p3_p4_complete.py test_veta2_veta3_research.py run_veta2_veta3_experiments.py test_veta1_research.py run_veta1_experiments.py test_veta4_research.py run_veta4_experiments.py test_veta5_iqc_research.py run_veta5_iqc_experiments.py test_veta6_control_synthesis.py run_veta6_control_synthesis.py; do",
    '"$venv_python" -B scripts/paso4b/test_veta2_veta3_research.py',
    '"$venv_python" -B scripts/paso4b/test_veta1_research.py',
    '"$venv_python" -B scripts/paso4b/test_veta4_research.py',
    '"$venv_python" -B scripts/paso4b/test_veta5_iqc_research.py',
    '"$venv_python" -B scripts/paso4b/test_veta6_control_synthesis.py',
    'QICN_LOTE_PYTHON="$venv_python" npm run --silent test:veta2-veta3 | tee "$receipts/vetas.json"',
    'QICN_LOTE_PYTHON="$venv_python" npm run --silent test:veta1 | tee "$receipts/veta1.json"',
    'QICN_LOTE_PYTHON="$venv_python" npm run --silent test:veta4 | tee "$receipts/veta4.json"',
    'QICN_LOTE_PYTHON="$venv_python" npm run --silent test:veta5 | tee "$receipts/veta5.json"',
    'QICN_LOTE_PYTHON="$venv_python" npm run --silent test:veta6 | tee "$receipts/veta6.json"',
    "--profile public --control sha256", "--profile full --output", "-S -B", "BLOCKED_PYTHON_ENV",
    "verify_closed_loop_hysteresis_controls.py --help", "verify_camino_a2.py --help"
  ]) assert.ok(code["python-controls"].includes(fragment), fragment);
  assert.deepEqual(jobs["ci-summary"].needs, JOBS.slice(0, 3));
  assert.equal(jobs["ci-summary"].if, "always()");
  const downloads = jobs["ci-summary"].steps.filter((step) => step.uses?.startsWith("actions/download-artifact@"));
  assert.deepEqual(downloads.map((step) => step.with.name), JOBS.slice(0, 3));
  assert.ok(downloads.every((step) => step["continue-on-error"] === true));
  assert.match(code["ci-summary"], /ci-public-receipts\.cjs summary/u);
  assert.equal(jobs["ci-summary"].steps.at(-1).if, "always()");
}

function requirements() {
  const dir = path.join(FRAMEWORK, "scripts", "paso4b");
  const manifest = fs.readFileSync(path.join(dir, "requirements-ci-public.txt"), "utf8").trim().split(/\r?\n/u);
  assert.deepEqual(manifest, ["numpy==2.2.6", "scipy==1.15.3", "jax==0.10.2", "jaxlib==0.10.2"]);
  const protectedPath = "rigid-identity-framework/scripts/paso4b/requirements-camino2.txt";
  const historical = JSON.parse(fs.readFileSync(path.join(REPO, INVENTORY), "utf8"));
  const pins = require("./lib/phase1b-conservation-pins.json");
  const baseline = fs.readFileSync(path.join(REPO, protectedPath));
  assert.ok(sha256(baseline) === historical.files[protectedPath]
    || normalizedMatch(baseline, pins.historical_lf_variants[protectedPath] || historical.files[protectedPath]));
  record("python_manifest_and_protected_requirements");
}

function receiptControls(work) {
  const put = (file, value) => fs.writeFileSync(path.join(work, file), JSON.stringify(value));
  const invoke = (job, exit, env = process.env) => {
    const child = run(process.execPath, [RECEIPTS, job, work], FRAMEWORK, env);
    assert.equal(child.status, exit, child.stdout + child.stderr);
    if (exit === 0) assert.equal(child.stderr, "");
    assert.equal(JSON.parse(child.stdout).verdict, exit === 0 ? "PASS" : "FAIL");
  };
  const reasons = ["BLOCKED_FOUNDATION_FIRST_GATES", "BLOCKED_NO_REGISTERED_HUMAN_REVIEWER"];
  const policy = {
    verdict: "BLOCKED_POLICY", v31_verdict: reasons[0], governance_verdict: reasons[1],
    policy_blocking_reasons: reasons, ...BOUNDARY
  };
  const release = [
    { verdict: "PASS", profiles: { node: {} }, ...BOUNDARY },
    { mode: "legacy_exact_tuple_regression", verdict: "LEGACY_EXACT_TUPLE_REGRESSION_PASS",
      v35_passed: "6/6", v35_verdict: "V35 all legacy verification: PASS; passed=6/6",
      v31_verdict: reasons[0], ...BOUNDARY }
  ];
  fs.writeFileSync(path.join(work, "node-release.log"), release.map((row) => JSON.stringify(row)).join("\n"));
  put("node-policy-input.json", { ...policy, verdict: "PASS" });
  invoke("node-canon", 1);
  assert.ok(!fs.existsSync(path.join(work, "node-canon.json")));
  put("node-policy-input.json", policy);
  invoke("node-canon", 0);
  record("expected_policy_block_required");
  const vetas = { verdict: "VETA2_VETA3_PASS", checked_kernel: true, checked_experiment: false,
    direct_mathlib: 94, files: 138, audited: 700, crlf: true,
    boundary: "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false · internal_synthetic_controlled_experiment", ...BOUNDARY };
  put("vetas.json", vetas);
  const veta1 = { ...vetas, verdict: "VETA1_PASS", experiment: null,
    boundary: "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false" };
  put("veta1.json", veta1);
  const veta6 = { ...veta1, verdict: "VETA6_PASS" };
  put("veta6.json", veta6);
  const veta5 = { ...veta1, verdict: "VETA5_PASS" };
  put("veta5.json", veta5);
  const veta4 = { ...veta1, verdict: "VETA4_PASS" };
  put("veta4.json", veta4);
  const coverage = {
    passed: true, public_lean_declarations: 1612, targets: 462, ...BOUNDARY,
    counts: { EXACT_MATCH: 250, FINITE_OR_PARTIAL_KERNEL: 26, PENDING_MATHLIB: 170, EMPIRICAL_OR_PROTOCOL_BOUNDED: 16 }
  };
  put("lean-coverage.json", coverage);
  const axioms = ["Classical.choice", "Quot.sound", "propext"];
  const receipt = {
    policy_boundary: veta6.boundary, verdict: "PASS", mode: "kernel-only", modules: Array.from({ length: 138 }, () => ({ cache_hit: false })),
    libraries: {
      QICNLean: { source_files: 113, aggregate_audited: true, public_declarations: 3096, kernel_symbols_audited: 4466, axioms },
      QICNLeanV2: { source_files: 25, aggregate_audited: true, public_declarations: 711, kernel_symbols_audited: 878, axioms }
    }, historical_v2_declarations_audited: 700, sorry: 0, extra_axioms: 0, ...BOUNDARY
  };
  put("summary.json", { ...receipt, sorry: 1 });
  invoke("lean-formal", 1);
  for (const library of Object.keys(receipt.libraries)) {
    for (const key of ["source_files", "public_declarations", "kernel_symbols_audited"]) {
      for (const delta of [-1, 1]) {
        const wrong = structuredClone(receipt);
        wrong.libraries[library][key] += delta;
        put("summary.json", wrong);
        invoke("lean-formal", 1);
      }
    }
  }
  for (const delta of [-1, 1]) {
    put("summary.json", receipt);
    for (const key of ["files", "audited", "direct_mathlib"]) {
      put("vetas.json", { ...vetas, [key]: vetas[key] + delta });
      invoke("lean-formal", 1);
    }
    put("vetas.json", vetas);
    for (const key of ["files", "audited", "direct_mathlib"]) {
      put("veta1.json", { ...veta1, [key]: veta1[key] + delta });
      invoke("lean-formal", 1);
    }
    put("veta1.json", veta1);
    for (const key of ["files", "audited", "direct_mathlib"]) {
      put("veta6.json", { ...veta6, [key]: veta6[key] + delta });
      invoke("lean-formal", 1);
    }
    put("veta6.json", veta6);
    for (const key of ["files", "audited", "direct_mathlib"]) {
      put("veta5.json", { ...veta5, [key]: veta5[key] + delta });
      invoke("lean-formal", 1);
    }
    put("veta5.json", veta5);
    for (const key of ["files", "audited", "direct_mathlib"]) {
      put("veta4.json", { ...veta4, [key]: veta4[key] + delta });
      invoke("lean-formal", 1);
    }
    put("veta4.json", veta4);
    put("summary.json", { ...receipt,
      historical_v2_declarations_audited: receipt.historical_v2_declarations_audited + delta });
    invoke("lean-formal", 1);
    const modules = structuredClone(receipt.modules);
    if (delta < 0) modules.pop();
    else modules.push({ cache_hit: false });
    put("summary.json", { ...receipt, modules });
    invoke("lean-formal", 1);
    put("summary.json", receipt);
    for (const key of ["public_lean_declarations", "targets"]) {
      put("lean-coverage.json", { ...coverage, [key]: coverage[key] + delta });
      invoke("lean-formal", 1);
    }
    for (const key of Object.keys(coverage.counts)) {
      const wrong = structuredClone(coverage);
      wrong.counts[key] += delta;
      put("lean-coverage.json", wrong);
      invoke("lean-formal", 1);
    }
    put("lean-coverage.json", coverage);
  }
  put("summary.json", receipt);
  invoke("lean-formal", 0);
  record("lean_counts_and_zero_extra_axioms");
  put("vetas.json", { ...vetas, checked_kernel: false, checked_experiment: true });
  const experiment = { ...BOUNDARY, verdict: "VETA1_CONTROLS_PASS", policy: veta1.boundary,
    direct_runs: 2, f10: 2, m3_rows: 6, m4_rows: 48, rival_fits: 24, rival_rows: 168,
    fixture: "synthetic_integrator_dry_run", deterministic: true, gradient_max: 1e-10,
    json_sha256: sha256(Buffer.from("fixture")), controls: { future: "BLOCKED_VETA1_FUTURE_LEAK",
      params: "BLOCKED_BUDGET_EXCEEDED", ops: "BLOCKED_BUDGET_EXCEEDED",
      alpha: "BLOCKED_PASSIVITY", prox: "BLOCKED_PASSIVITY" } };
  const pythonVeta1 = { ...veta1, checked_kernel: false, checked_experiment: true, experiment };
  put("veta1.json", pythonVeta1);
  const pythonVeta4 = { ...veta4, checked_kernel: false, checked_experiment: true,
    experiment: { ...BOUNDARY, verdict: "VETA4_CONTROLS_PASS", policy: veta4.boundary,
      fixture: "synthetic_stop_bank", direct_runs: 2, f10: 2, deterministic: true, rows: [4, 30, 3],
      json_sha256: sha256(Buffer.from("fixture4")), controls: { m0: "BLOCKED_VETA4_TARGET_LEAK",
        absolute: "BLOCKED_VETA4_TARGET_LEAK", dense: "BLOCKED_VETA4_SPARSITY_VIOLATION" } } };
  put("veta4.json", pythonVeta4);
  const pythonVeta5 = { ...veta5, checked_kernel: false, checked_experiment: true,
    experiment: { ...BOUNDARY, verdict: "VETA5_CONTROLS_PASS", policy: veta5.boundary,
      fixture: "synthetic_popov_resonator", direct_runs: 2, f10: 2, deterministic: true, rows: [8, 2, 9],
      json_sha256: sha256(Buffer.from("fixture5")), controls: {
        weight: "BLOCKED_VETA5_IQC_CERTIFICATE", kyp: "BLOCKED_VETA5_IQC_CERTIFICATE",
        params: "BLOCKED_VETA5_BUDGET", ops: "BLOCKED_VETA5_BUDGET",
        shortage: "BLOCKED_VETA5_UNCOMPENSATED_SHORTAGE" } } };
  put("veta5.json", pythonVeta5);
  const pythonVeta6 = { ...veta6, checked_kernel: false, checked_experiment: true,
    experiment: { ...BOUNDARY, verdict: "VETA6_CONTROLS_PASS", policy: veta6.boundary,
      fixture: "uncertain_force_bank", evidence: "internal_synthetic_controlled_experiment",
      direct_runs: 2, f10: 2, deterministic: true, rows: [4, 2, 27],
      json_sha256: sha256(Buffer.from("fixture6")), controls: {
        box: "BLOCKED_VETA6_BOX", energy: "BLOCKED_VETA6_ENERGY", fir: "BLOCKED_VETA6_FIR",
        m0: "BLOCKED_VETA6_LEAK", ops: "BLOCKED_VETA6_BUDGET", params: "BLOCKED_VETA6_BUDGET",
        plant: "BLOCKED_VETA6_LEAK", schur: "BLOCKED_VETA6_SCHUR" } } };
  put("veta6.json", pythonVeta6);
  const verdicts = {
    passivity_sign: "BLOCKED_PASSIVITY_CERTIFICATE", kyp_or_energy: "BLOCKED_PASSIVITY_CERTIFICATE",
    budget: "BLOCKED_HYSTERESIS_BUDGET", taps_symmetry: "BLOCKED_ASYMMETRIC_TAPS",
    ops: "BLOCKED_HYSTERESIS_OPS_BUDGET", adjoint: "BLOCKED_ADJOINT",
    leak_future_y: "BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING",
    label_separation: "BLOCKED_SIMULATOR_MIXED_WITH_HARDWARE", replay_tamper: "BLOCKED_HYSTERESIS_REPLAY"
  };
  const controls = Object.fromEntries(Object.entries(verdicts).map(([name, verdict]) =>
    [name, { code: 2, verdict, log_sha256: sha256(Buffer.from(`fixture:${name}`)) }]));
  const guards = ["BLOCKED_OUTPUT_REQUIRED", "BLOCKED_OUTPUT_INSIDE_REPOSITORY",
    "BLOCKED_OUTPUT_NOT_DIRECTORY", "BLOCKED_PYTHON_ENV"];
  const ruta = { verdict: "PASS", profile: "public", controls,
    cli: Object.fromEntries(guards.map((verdict) => [verdict, { code: 2, verdict }])),
    skipped_due_to_external_data: ["sha256"], ...BOUNDARY };
  put("ruta-a-public-input.json", { ...ruta, skipped_due_to_external_data: [] });
  invoke("python-controls", 1);
  put("ruta-a-public-input.json", { ...ruta, controls: { ...controls, adjoint: { ...controls.adjoint, verdict: "BLOCKED_POLICY" } } });
  invoke("python-controls", 1);
  put("ruta-a-public-input.json", ruta);
  for (const key of ["direct_runs", "f10", "m3_rows", "m4_rows", "rival_fits", "rival_rows"]) {
    for (const delta of [-1, 1]) {
      put("veta1.json", { ...pythonVeta1, experiment: { ...experiment, [key]: experiment[key] + delta } });
      invoke("python-controls", 1);
    }
  }
  put("veta1.json", pythonVeta1);
  for (const delta of [-1, 1]) {
    for (const key of ["direct_runs", "f10", 0, 1, 2]) {
      const wrong = structuredClone(pythonVeta6);
      if (typeof key === "number") wrong.experiment.rows[key] += delta;
      else wrong.experiment[key] += delta;
      put("veta6.json", wrong);
      invoke("python-controls", 1);
    }
  }
  put("veta6.json", pythonVeta6);
  for (const delta of [-1, 1]) {
    for (const key of ["direct_runs", "f10", 0, 1, 2]) {
      const wrong = structuredClone(pythonVeta5);
      if (typeof key === "number") wrong.experiment.rows[key] += delta;
      else wrong.experiment[key] += delta;
      put("veta5.json", wrong);
      invoke("python-controls", 1);
    }
  }
  put("veta5.json", pythonVeta5);
  for (const delta of [-1, 1]) {
    for (const key of ["direct_runs", "f10", 0, 1, 2]) {
      const wrong = structuredClone(pythonVeta4);
      if (typeof key === "number") wrong.experiment.rows[key] += delta;
      else wrong.experiment[key] += delta;
      put("veta4.json", wrong);
      invoke("python-controls", 1);
    }
  }
  put("veta4.json", pythonVeta4);
  invoke("python-controls", 0);
  record("public_exclusion_is_explicit");

  const needs = Object.fromEntries(JOBS.slice(0, 3).map((job) => [job, { result: "success" }]));
  const summary = path.join(work, "step-summary.md");
  const env = { ...process.env, QICN_CI_NEEDS: JSON.stringify(needs), GITHUB_STEP_SUMMARY: summary };
  invoke("summary", 0, env);
  assert.match(fs.readFileSync(summary, "utf8"), /BLOCKED_POLICY.*BLOCKED_FOUNDATION_FIRST_GATES.*BLOCKED_NO_REGISTERED_HUMAN_REVIEWER/u);
  invoke("summary", 1, { ...env, QICN_CI_NEEDS: JSON.stringify({ ...needs, "lean-formal": { result: "cancelled" } }) });
  record("failed_job_rejects_even_with_receipt");
  fs.unlinkSync(path.join(work, "lean-formal.json"));
  invoke("summary", 1, env);
  assert.equal(JSON.parse(fs.readFileSync(path.join(work, "ci-science-summary.json"), "utf8"))
    .profiles["lean-formal"].receipt_status, "MISSING");
  record("missing_receipt_rejects_even_with_success");
}

function main() {
  assert.equal(process.argv.length, 2, "Unexpected test option");
  const workflow = fs.readFileSync(WORKFLOW, "utf8");
  workflowContract(workflow);
  record("offline_workflow_contract");
  for (const [name, text] of [
    ["serial_required", workflow.replace("--kernel-only", "")],
    ["no_veta1_kernel_evidence", workflow.replace("QICN_VETA1_SUMMARY", "UNUSED")],
    ["no_veta4_kernel_evidence", workflow.replace("QICN_VETA4_SUMMARY", "UNUSED")],
    ["no_veta5_kernel_evidence", workflow.replace("QICN_VETA5_SUMMARY", "UNUSED")],
    ["no_veta6_kernel_evidence", workflow.replace("QICN_VETA6_SUMMARY", "UNUSED")],
    ["no_kernel_evidence", workflow.replace("QICN_VETAS_SUMMARY", "UNUSED")],
    ["duplicate_yaml_key", workflow.replace("permissions: {}", "permissions: {}\npermissions: {}")],
    ["write_permission", workflow.replace("{ contents: read }", "{ contents: write }")],
    ["mutable_action", workflow.replace(/actions\/checkout@[0-9a-f]{40}/u, "actions/checkout@v7")],
    ["unchecked_policy", workflow.replace('test "$policy_exit" -eq 2', 'test "$policy_exit" -eq 0')]
  ]) {
    assert.throws(() => workflowContract(text));
    record(name);
  }
  requirements();
  withTemporaryDirectory("qicn-phase1d-ci-", (dir) => {
    const python = process.env.QICN_PHASE1A_BASE_PYTHON || (process.platform === "win32" ? "python" : "python3");
    const output = path.join(dir, "must-not-exist");
    const child = run(python, ["-S", "-B", "scripts/paso4b/verify_ruta_a_controls.py",
      "--profile", "public", "--output", output]);
    assert.equal(child.status, 2, child.stdout + child.stderr);
    assert.match(child.stdout, /^BLOCKED_PYTHON_ENV\r?\n$/u);
    assert.equal(child.stderr, "");
    assert.ok(!fs.existsSync(output));
    record("public_profile_F10", "BLOCKED_PYTHON_ENV");
    const unknown = run(process.execPath, [__filename, "--unknown"]);
    assert.equal(unknown.status, 1);
    assert.equal(JSON.parse(unknown.stdout).verdict, "PHASE_1D_CI_FAIL");
    record("unknown_option_rejected");
    receiptControls(dir);
  });
  console.log(JSON.stringify({ policy_boundary: POLICY_BOUNDARY, verdict: "PHASE_1D_CI_PASS", checks, ...BOUNDARY }));
}

try {
  main();
} catch (error) {
  console.error(error.message);
  console.log(JSON.stringify({ policy_boundary: POLICY_BOUNDARY, verdict: "PHASE_1D_CI_FAIL", checks, ...BOUNDARY }));
  process.exitCode = 1;
}
