"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { execFileSync } = require("node:child_process");
const { FRAMEWORK, sha256, BOUNDARY, lfText, run, withTemporaryDirectory } =
  require("./lib/phase1b-runtime.cjs");

const boundary = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false · internal_synthetic_controlled_experiment";
const pinned = {
  "lean/QICNLeanV2/ConvexWipingOutGeometry.lean": "5ab37a741cacbf21ae0c7e7862301fb6b50e78c310d4786b3aa9fd84563c1490",
  "lean/QICNLeanV2/EllipsoidSynchronization.lean": "19917abf100e4f2799f3ec4168de0dd75f284b3e404ed71e14fdb46dded33d11",
  "lean/QICNLeanV2/InvasivenessDualityAndNonlinearProbing.lean": "f840214ff16fb1f92a6bdc30111bc04622c66d91583f82e2ffa949450e022404",
  "scripts/paso4b/run_veta2_veta3_experiments.py": "f3993b99cca08a663cdd5299ed5025bbeb302fa6247decf55419b02973613b3e",
  "scripts/paso4b/test_veta2_veta3_research.py": "1b74eef84b8e32617de0366d377b83137388fa92d5918703345d0b1b85c5e427"
};
const totals = {
  QICNLean: [113, 3096, 4466],
  QICNLeanV2: [19, 559, 699]
};
const allowed = ["Classical.choice", "Quot.sound", "propext"];
const read = file => fs.readFileSync(path.join(FRAMEWORK, file));
let rejected = 0;
function reject(check) {
  assert.throws(check, assert.AssertionError);
  rejected++;
}
function portable(text) {
  assert.doesNotMatch(text, /(?:[a-z]:[\\/]+Users[\\/]|\/(?:home|Users|mnt|tmp)\/)/iu);
}
function checkFile(file, bytes) {
  const text = lfText(bytes);
  assert.equal(typeof text, "string");
  portable(text);
  assert.equal(sha256(text), pinned[file], file);
  if (file.endsWith(".lean")) {
    assert.doesNotMatch(text, /\b(?:sorry|sorryAx|admit|axiom|opaque|unsafe|native_decide|implemented_by)\b/u);
    const mod = "QICNLeanV2." + path.basename(file, ".lean");
    assert.equal(umbrella.filter(line => line === "import " + mod).length, 1);
    const names = Array.from(text.matchAll(/^(?:def|theorem|lemma|abbrev|structure) (\S+)/gmu),
      m => mod + "." + m[1]);
    assert.deepEqual(names.sort(), audited.filter(n => n.startsWith(mod + ".")).sort());
  }
  const mutation = Buffer.from(bytes);
  mutation[0] ^= 1;
  reject(() => assert.equal(sha256(lfText(mutation)), pinned[file]));
  return text;
}

const umbrella = lfText(read("lean/QICNLeanV2.lean")).split("\n");
const audited = Array.from(lfText(read("lean/AuditQICNLeanV2.lean"))
  .matchAll(/^#print axioms (\S+)/gmu), m => m[1]);
assert.equal(audited.length, 548);
assert.equal(new Set(audited).size, 548);
withTemporaryDirectory("qicn-vetas-", dir => {
  const git = args => execFileSync("git", args, { cwd: dir, stdio: "pipe" });
  git(["init", "--quiet"]);
  git(["config", "core.autocrlf", "true"]);
  for (const file of Object.keys(pinned)) {
    const text = checkFile(file, read(file));
    fs.writeFileSync(path.join(dir, path.basename(file)), text);
  }
  git(["add", "--", ...Object.keys(pinned).map(file => path.basename(file))]);
  git(["checkout-index", "--prefix=windows/", "--all"]);
  for (const file of Object.keys(pinned)) {
    const bytes = fs.readFileSync(path.join(dir, "windows", path.basename(file)));
    assert.ok(bytes.includes("\r\n"));
    checkFile(file, bytes);
  }
});
reject(() => portable(["C:", "Users", "fixture"].join("\\")));
reject(() => portable(["", "home", "fixture"].join("/")));

const modules = new Set();
const direct = new Set();
for (const [lib, [count]] of Object.entries(totals)) {
  const files = fs.readdirSync(path.join(FRAMEWORK, "lean", lib), { recursive: true })
    .filter(f => f.endsWith(".lean")).map(f => path.join(lib, f));
  files.push(lib + ".lean");
  assert.equal(files.length, count);
  for (const file of files) {
    modules.add(file.slice(0, -5).split(path.sep).join("."));
    const code = read(path.join("lean", file)).toString("utf8").replace(/\r\n/gu, "\n").replace(/\/-[\s\S]*?-\/|--[^\n]*/gu, "");
    for (const [, imp] of code.matchAll(/^\s*(?:(?:public|private|meta)\s+)*import\s+(?:all\s+)?(Mathlib[\w.]*)\b/gmu)) {
      direct.add(imp);
    }
  }
}
function checkImports(imports) {
  assert.equal(imports.size, 94);
  assert.equal(sha256([...imports].sort().join("\n")), "275abda62fb9403544bacfdd4d99011bcf3b6b722c45cd73082b6016a0cf47a2");
}
checkImports(direct);
reject(() => checkImports(new Set([...direct, "Mathlib.Outside"])));
reject(() => checkImports(new Set([...direct].slice(1))));
reject(() => checkImports(new Set([...direct].slice(1).concat("Mathlib.Outside"))));

function audit(r) {
  assert.equal(r.verdict, "PASS");
  assert.equal(r.mode, "kernel-only");
  assert.match(r.lean_version, /^Lean \(version 4\.31\.0,/u);
  for (const [k, v] of Object.entries(BOUNDARY)) assert.equal(r[k], v);
  assert.equal(r.sorry, 0);
  assert.equal(r.extra_axioms, 0);
  assert.equal(r.historical_v2_declarations_audited, 548);
  assert.equal(r.modules.length, 132);
  assert.deepEqual(new Set(r.modules.map(row => row.module)), modules);
  assert.deepEqual(Object.keys(r.libraries).sort(), Object.keys(totals));
  for (const [name, [n, pub, symbols]] of Object.entries(totals)) {
    const lib = r.libraries[name];
    assert.equal(lib.aggregate_audited, true);
    assert.deepEqual([lib.modules, lib.source_files, lib.public_declarations, lib.kernel_symbols_audited],
      [n - 1, n, pub, symbols]);
    assert.deepEqual(lib.axioms.slice().sort(), allowed);
    const group = r.modules.filter(m => m.library === name);
    assert.equal(group.length, n);
    for (const row of group) {
      assert.equal(row.module.split(".")[0], name);
      assert.equal(row.cache_hit, false);
      assert.ok(row.axioms.every(a => allowed.includes(a)));
    }
    for (const key of ["public_declarations", "kernel_symbols_audited"]) {
      assert.equal(group.reduce((sum, m) => sum + m[key], 0), lib[key]);
    }
  }
}

const python = process.env.QICN_LOTE_PYTHON || (process.platform === "win32" ? "python" : "python3");
function execute(args, exit) {
  // run decodes pipes as UTF-8 even when Windows defaults to a legacy code page.
  const child = run(python, args, FRAMEWORK, { ...process.env, PYTHONIOENCODING: "utf-8" });
  assert.equal(child.error, undefined);
  assert.equal(child.status, exit, child.stderr);
  assert.equal(child.stderr, "");
  return child.stdout.replace(/\r\n/gu, "\n");
}
assert.equal(execute(["-S", "-B", "-c", "print(chr(183))"], 0), "·\n");
for (const file of Object.keys(pinned).filter(f => f.endsWith(".py"))) {
  assert.equal(execute(["-S", "-B", file], 2), "BLOCKED_PYTHON_ENV\n");
}
const summary = process.env.QICN_VETAS_SUMMARY;
if (summary) {
  const receipt = JSON.parse(fs.readFileSync(summary, "utf8"));
  audit(receipt);
  for (const delta of [-1, 1]) {
    for (const lib of Object.keys(totals)) {
      for (const key of ["modules", "source_files", "public_declarations", "kernel_symbols_audited"]) {
        const altered = structuredClone(receipt);
        altered.libraries[lib][key] += delta;
        reject(() => audit(altered));
      }
    }
    for (const key of ["historical_v2_declarations_audited", "sorry", "extra_axioms"]) {
      reject(() => audit({ ...receipt, [key]: receipt[key] + delta }));
    }
    const altered = structuredClone(receipt);
    if (delta > 0) altered.modules.push(altered.modules[0]);
    else altered.modules.pop();
    reject(() => audit(altered));
  }
  const hashes = new Map(receipt.modules.map(row => [row.module, row.receipt_sha256]));
  for (const row of receipt.modules) {
    const name = row.module;
    const file = "lean/" + name.replaceAll(".", "/") + ".lean";
    const raw = fs.readFileSync(path.join(path.dirname(summary), name + ".receipt.json"));
    assert.equal(sha256(raw), row.receipt_sha256);
    const detail = JSON.parse(raw);
    assert.equal(detail.module, name);
    assert.equal(detail.library, row.library);
    assert.equal(detail.mode, receipt.mode);
    assert.equal(detail.lean_version, receipt.lean_version);
    assert.equal(detail.source_sha256, sha256(read(file)), file);
    assert.equal(detail.auditor_sha256, sha256(read("scripts/verify-lean.py")));
    for (const [dep, hash] of Object.entries(detail.dependency_receipts)) {
      assert.equal(hash, hashes.get(dep), dep);
    }
    assert.equal(detail.declarations.length, row.public_declarations);
    assert.equal(Object.keys(detail.axioms_by_declaration).length, row.kernel_symbols_audited);
    const axioms = [...new Set(Object.values(detail.axioms_by_declaration).flat())].sort();
    assert.deepEqual(axioms, row.axioms);
    if (Object.hasOwn(pinned, file)) {
      assert.deepEqual(detail.declarations.slice().sort(), audited.filter(n => n.startsWith(name + ".")).sort());
      const altered = Buffer.from(raw);
      altered[0] ^= 1;
      reject(() => assert.equal(sha256(altered), row.receipt_sha256));
    }
  }
} else {
  const r = JSON.parse(execute(["-B", "scripts/paso4b/test_veta2_veta3_research.py"], 0));
  assert.equal(r.verdict, "VETA2_VETA3_CONTROLS_PASS");
  assert.deepEqual([r.runs, r.rows, r.boundary], [6, 96, boundary]);
  for (const [k, v] of Object.entries(BOUNDARY)) assert.equal(r[k], v);
}
console.log(JSON.stringify({ verdict: "VETA2_VETA3_PASS", direct_mathlib: direct.size,
  checked_kernel: Boolean(summary), checked_experiment: !summary, crlf: true,
  files: modules.size, audited: audited.length, rejected, boundary, ...BOUNDARY }));
