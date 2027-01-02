"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { spawnSync, execFileSync } = require("node:child_process");
const { FRAMEWORK, sha256, BOUNDARY, withTemporaryDirectory } = require("./lib/phase1b-runtime.cjs");

const lf = s => s.replace(/\r\n/gu, "\n");
const read = file => lf(fs.readFileSync(path.join(FRAMEWORK, file), "utf8"));
const base = "docs/ai-platform-outputs/repair-plans/RUTA6_PAQUETE_LEAN_Y_MECANIZACION_2026-11-14/COVERAGE_MATRIX_419";
const modules = {
  "QICNPaper2DamageChar": "f661b1919b354853fc60321c2c995c0b94cb56d69142ee1aeece4d57c0859238",
  "QICNPaper4BaseCoreBridge": "bd3b28646abe3df6da5764abf064a7aa20c590e76171411c4d25bd2105160d86",
  "QICNPaper2InverseSystem": "be10f638508fffb2c43a2a6dcda3a19951a8ebfb60418c0aba231adb33296525",
  "QICNPaper2AssignmentAndContinuity": "f02d395fa7ed8f07a9d10b4947dfc51f4dbd9736bc780a42ba077e05c2baaeaf",
  "QICNPaper2LossAndStability": "2944cbd99231b71d989bc8843b96faf4dd29fa31d3848f211c395252a453293c",
  "QICNPaper2BranchesAndDichotomy": "3148697812a4fa08c08f4a0f38aa094a2790ca3cb911e066b53f2a20d13aee53",
  "QICNPaper2MinimaxAndTernary": "f7aed45800c11f9c63dd1d1ad9a61456a1174df68ac58f2baf7139e2ae988eaf",
  "QICNPaper2JointTowers": "ec1931b79fa2845d4179b5c62f0f2e258a83e0cc3e51921824259defbac23e6e",
  "QICNPaper3C3AndObstructions": "db5a6ebf0adb2705be3f85a9364737c361176f796f8df0aebc3b4b6fc3186b95",
  "QICNPaper3ProfiniteAndSymbolic": "226ab611adb638b6ee8fb1268570050f1d6105f6912a090a5cf3f3bbe6177818",
  "QICNPaper3SpectralAndBudget": "7fd98ff3af5192a2be5d3c11292cff8470c68e5d5af6eb41147a43059fe09c18",
  "QICNPaper3ClosureAndMinimality": "8516b5a3c4ad196d7db73d4f3f62a30f51da844924d81ebc2730cbd916a4d41e",
  "QICNPaper3UniversalityAndRigidity": "345ceb37245948d4df5fa1cd83d697c18a09000e223afca41a5b224b11f31db5"
};
const matrices = {
  "json": "566870b105b4c37de61968fa029a5931190b77b598f6dca10269500a2cfee33e",
  "md": "db7e91c084e9a13412cf7f65c94a30d5f5e63297215dcaafa87594460cafe471"
};
const exclusions = "5ec67ae313ff8fccc7a98a9c3146afe5e446db3207892622dcbf7d5a362c7507";
const counts = { EXACT_MATCH: 250, FINITE_OR_PARTIAL_KERNEL: 26,
  PENDING_MATHLIB: 170, EMPIRICAL_OR_PROTOCOL_BOUNDED: 16 };
const boundary = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false";
const damageId = "paper2:proposition:prop-damage-char";
const expected = {
  QICNLean: [113, 3096, 4466],
  QICNLeanV2: [25, 711, 878]
};

let rejected = 0;
function reject(fn) {
  assert.throws(fn, assert.AssertionError);
  rejected++;
}
function mutate(s) {
  const bytes = Buffer.from(s);
  bytes[0] ^= 1;
  return bytes.toString("utf8");
}
function portable(s) {
  assert.doesNotMatch(s, /(?:[A-Z]:[\\/]Users[\\/]|\/home\/|\/Users\/)/iu);
}
function pinned(s, digest) {
  portable(s);
  assert.equal(sha256(lf(s)), digest);
}
function checkText(s, digest) {
  pinned(s, digest);
  pinned(s.replace(/\n/gu, "\r\n"), digest);
  reject(() => pinned(mutate(s), digest));
}
function imports(text) {
  const clean = text.replace(/\/-[\s\S]*?-\/|--[^\n]*/gu, "");
  return [...clean.matchAll(/^\s*(?:(?:public|meta|private)\s+)*import\s+(?:all\s+)?(Mathlib[\w.]*)/gmu)]
    .map(m => m[1]);
}
const umbrella = read("lean/QICNLean.lean").split("\n");
assert.equal(Object.keys(modules).length, 13);
for (const [name, digest] of Object.entries(modules)) {
  const s = read("lean/QICNLean/" + name + ".lean");
  checkText(s, digest);
  assert.doesNotMatch(s, /\b(?:sorry|sorryAx|admit|axiom|unsafe|native_decide|implemented_by)\b/u);
  assert.equal(umbrella.filter(l => l === "import QICNLean." + name).length, 1);
}
const dependencyList = [];
for (const [lib, [count]] of Object.entries(expected)) {
  const dir = "lean/" + lib;
  const sources = fs.readdirSync(path.join(FRAMEWORK, dir), { recursive: true })
    .filter(f => f.endsWith(".lean")).map(f => dir + "/" + f);
  sources.push(dir + ".lean");
  assert.equal(sources.length, count);
  for (const file of sources) dependencyList.push(...imports(read(file)));
}
function checkImports(extra) {
  const set = new Set([...dependencyList, ...imports(extra)]);
  assert.equal(set.size, 94);
  assert.equal(sha256([...set].sort().join("\n")), "275abda62fb9403544bacfdd4d99011bcf3b6b722c45cd73082b6016a0cf47a2");
  return set.size;
}
const direct_mathlib = checkImports("");
reject(() => checkImports("import Mathlib.Logic.Function.Basic\n"));
reject(() => portable(["", "home", "example", "proof"].join("/")));
reject(() => portable(["C:", "Users", "example", "proof"].join("\\")));

const raw = read(base + ".json"), md = read(base + ".md");
checkText(raw, matrices.json);
checkText(md, matrices.md);
withTemporaryDirectory("qicn-p234-", dir => {
  const git = args => execFileSync("git", args, { cwd: dir, stdio: "pipe" });
  git(["init", "--quiet"]);
  git(["config", "core.autocrlf", "true"]);
  const records = Object.entries(modules).map(([name, hash]) => [name + ".lean", read("lean/QICNLean/" + name + ".lean"), hash]);
  records.push(["matrix.json", raw, matrices.json], ["matrix.md", md, matrices.md]);
  for (const [file, body] of records) fs.writeFileSync(path.join(dir, file), body);
  git(["add", "--", ...records.map(([file]) => file)]);
  git(["checkout-index", "--prefix=win/", "--all"]);
  for (const [file, , digest] of records) {
    const text = fs.readFileSync(path.join(dir, "win", file), "utf8");
    assert.ok(text.includes("\r\n"));
    pinned(text, digest);
  }
});
const data = JSON.parse(raw);
const lines = md.split("\n");
assert.equal(data.rows.length, 462);
assert.equal(new Set(data.rows.map(row => row.registry_id)).size, 462);
assert.deepEqual(data.counts, counts);
assert.equal(data.registry_sha256, sha256(read("registry/theorems.jsonl")));
for (const [key, count] of Object.entries(counts)) {
  assert.equal(data.rows.filter(row => row.classification === key).length, count);
}
const excluded = data.rows.filter(row => row.classification === "EMPIRICAL_OR_PROTOCOL_BOUNDED");
assert.equal(excluded.length, 16);
const lineFor = id => {
  const matches = lines.filter(l => l.startsWith("| " + String.fromCharCode(96) + id + String.fromCharCode(96) + " |"));
  assert.equal(matches.length, 1);
  return matches[0];
};
const excludedText = excluded.map(row => JSON.stringify(row) + "\n" + lineFor(row.registry_id));
function frozen(rows) {
  assert.equal(sha256(rows.join("\n")), exclusions);
}
frozen(excludedText);
for (let i = 0; i < excluded.length; ++i) {
  const copy = excludedText.slice();
  copy[i] = mutate(copy[i]);
  reject(() => frozen(copy));
}
const reading = String.raw`Under the positive-displacement and common-domain lower-bound hypotheses of Theorem~\ref{thm:fragmentation}, $\sup_\varepsilon D_\varepsilon(\Phi)>0$.`;
const damageWitnesses = ["damage_char", "HiddenTag.literal_counterexample"].map(name => ({
  module: "QICNLean.QICNPaper2DamageChar", symbol: "QICNLean.Paper2." + name
}));
function checkDamage(row) {
  assert.equal(row.classification, "EXACT_MATCH");
  assert.equal(row.source_statement_sha256, "66df8dc1f12c41cd829fa756694f5ab256a9ffc52965f8d989b0248eff9a82cc");
  assert.deepEqual(row.lean_witnesses, damageWitnesses);
  assert.ok(row.fidelity_notes.includes(reading));
  assert.ok(row.fidelity_notes.includes("Subfase 2B"));
  assert.ok(lineFor(damageId).includes(row.fidelity_notes));
}
const damageRow = data.rows.find(r => r.registry_id === damageId);
checkDamage(damageRow);
for (const w of damageWitnesses) reject(() => checkDamage({ ...damageRow, lean_witnesses: [w] }));
reject(() => checkDamage({ ...damageRow, fidelity_notes: damageRow.fidelity_notes.replace(reading, "") }));

const promoted = new Set();
for (const [paper, total, exact] of [["paper2", 35, 35], ["paper3", 34, 34], ["paper4", 7, 7]]) {
  const rows = data.rows.filter(r => r.paper === paper);
  assert.equal(rows.length, total);
  assert.equal(rows.filter(r => r.classification === "EXACT_MATCH").length, exact);
  for (const r of rows) {
    assert.equal(r.source_statement_sha256, sha256(r.source_statement_tex));
    const line = lineFor(r.registry_id);
    assert.equal(line.split(" | ")[2], r.classification);
    assert.deepEqual(r.remaining_obligations, []);
    assert.ok(r.lean_witnesses.length > 0);
    for (const w of r.lean_witnesses) {
      assert.ok(line.includes(w.symbol));
      if (Object.hasOwn(modules, w.module.slice("QICNLean.".length))) promoted.add(r.registry_id);
    }
  }
}
assert.equal(promoted.size, 67);
// Independent projections from 256de5ad. Preserve the source order, statements
// and every field of the 395 rows outside the preregistered targets.
const source = data.rows.map(r => [r.registry_id, r.source_statement_sha256, r.source_statement_tex]);
const unchanged = data.rows.filter(r => !promoted.has(r.registry_id));
assert.equal(unchanged.length, 395);
for (const [rows, digest] of [
  [source, "5a4cefbd68ee4b6ea36230eb3cbc01bb37bae45e33ee2916d5b2a43ed2093739"],
  [unchanged, "cc3056961416ef74caf503f36831d19e5ea8597f9b4090393c5e499c0a78f0ef"]
]) {
  const packed = JSON.stringify(rows);
  assert.equal(sha256(packed), digest);
  reject(() => assert.equal(sha256(mutate(packed)), digest));
}
assert.deepEqual(data.rows.filter(r => r.priority === 1 && r.classification === "PENDING_MATHLIB")
  .map(r => r.paper).sort(), ["paper5", "paper9"]);

function audit(summary) {
  assert.equal(summary.verdict, "PASS");
  for (const [key, value] of Object.entries(BOUNDARY)) assert.equal(summary[key], value);
  assert.equal(summary.sorry, 0);
  assert.equal(summary.extra_axioms, 0);
  assert.equal(summary.historical_v2_declarations_audited, 700);
  assert.equal(summary.modules.length, 138);
  assert.equal(new Set(summary.modules.map(r => r.module)).size, 138);
  assert.ok(summary.modules.every(r => r.cache_hit === false));
  for (const [name, totals] of Object.entries(expected)) {
    const lib = summary.libraries[name];
    assert.deepEqual([lib.source_files, lib.public_declarations, lib.kernel_symbols_audited], totals);
    const group = summary.modules.filter(r => r.library === name);
    assert.equal(group.length, totals[0]);
    for (const k of ["public_declarations", "kernel_symbols_audited"]) {
      assert.equal(group.reduce((n, r) => n + r[k], 0), lib[k]);
    }
    assert.deepEqual(lib.axioms.slice().sort(), ["Classical.choice", "Quot.sound", "propext"]);
  }
  for (const m of Object.keys(modules)) assert.ok(summary.modules.some(r => r.module === "QICNLean." + m));
}
const receipt = process.env.QICN_P234_SUMMARY;
if (receipt) {
  const summary = JSON.parse(fs.readFileSync(receipt, "utf8"));
  audit(summary);
  for (const lib of Object.keys(expected)) {
    for (const key of ["source_files", "public_declarations", "kernel_symbols_audited"]) {
      for (const delta of [-1, 1]) {
        const altered = structuredClone(summary);
        altered.libraries[lib][key] += delta;
        reject(() => audit(altered));
      }
    }
  }
}

const python = process.env.QICN_LOTE_PYTHON || (process.platform === "win32" ? "python" : "python3");
function run(args, code) {
  const result = spawnSync(python, args, { cwd: FRAMEWORK, encoding: "utf8" });
  assert.equal(result.error, undefined);
  assert.equal(result.status, code, result.stderr);
  assert.equal(result.stderr, "");
  return lf(result.stdout);
}
const inventory = JSON.parse(run(["-B", "scripts/verify-lean-coverage.py"], 0));
function checkInventory(result) {
  assert.equal(result.public_lean_declarations, 1612);
  assert.deepEqual(result.counts, counts);
}
checkInventory(inventory);
for (const delta of [-1, 1]) {
  reject(() => checkInventory({ ...inventory, public_lean_declarations: inventory.public_lean_declarations + delta }));
  for (const key of Object.keys(counts)) {
    reject(() => checkInventory({ ...inventory, counts: { ...inventory.counts, [key]: counts[key] + delta } }));
  }
}
if (!receipt) {
  const test = ["-B", "scripts/paso4b/test_p2_p3_p4_complete.py"];
  assert.equal(run(["-S", ...test], 2), "BLOCKED_PYTHON_ENV\n");
  assert.deepEqual(JSON.parse(run(test, 0)), { packet_cases: 512, policy_cases: 14,
    histories: 64, prefix_budgets: 9, radius_cases: 256, cuts: 65, comparisons: 402,
    displacement: 1, damage: 0, visible_damage: 1, boundary });
}
console.log(JSON.stringify({ verdict: "P234_CONTROLS_PASS", promoted: promoted.size,
  editorial_reading: damageId, direct_mathlib, counts, rejected, crlf: true,
  kernel_receipt_checked: Boolean(receipt), boundary, ...BOUNDARY }));
