"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { execFileSync } = require("node:child_process");
const { FRAMEWORK, BOUNDARY, readJson, run, sha256, withTemporaryDirectory } =
  require("./phase1b-runtime.cjs");

// BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false
// Lean attaches source ranges to this constructor and its eight projections.
// Derive them from the structure, independently of the #print list.
function loopDeclarations(mod, source) {
  if (mod !== "QICNLeanV2.NonPassiveClosedLoopIQC") return [];
  const block = source.match(/^structure Loop\b[\s\S]*? : Prop where\r?\n([\s\S]*?)\r?\n\r?\n/mu);
  assert.ok(block);
  const fields = Array.from(block[1].matchAll(/^  (\w+) :/gmu), match => match[1]);
  assert.deepEqual(fields, ["weights", "level", "diff", "gain", "energy", "mem", "step", "plant"]);
  return ["mk", ...fields].map(name => mod + ".Loop." + name);
}

function researchGate({ pinned, boundary, counts, audited, historical, strict,
                        summary, test, validate, verdict }) {
  const read = file => fs.readFileSync(path.join(FRAMEWORK, file));
  const audit = Array.from(historical("lean/AuditQICNLeanV2.lean")
    .matchAll(/^#print axioms (\S+)/gmu), match => match[1]);
  assert.equal(audit.length, audited);
  assert.equal(new Set(audit).size, audited);
  const umbrella = historical("lean/QICNLeanV2.lean").split("\n");
  const names = mod => audit.filter(name => name.startsWith(mod + ".")).sort();
  let rejected = 0;
  function reject(check) {
    assert.throws(check, assert.AssertionError);
    rejected++;
  }

  function verifySource(file, bytes) {
    const code = strict(bytes);
    assert.equal(typeof code, "string", file);
    assert.equal(sha256(code), pinned[file], file);
    assert.doesNotMatch(code, /(?:[a-z]:[\\/]+Users[\\/]|\/(?:home|Users|mnt|tmp)\/)/iu);
    if (file.endsWith(".lean")) {
      const mod = "QICNLeanV2." + path.basename(file, ".lean");
      assert.doesNotMatch(code, /\b(?:sorry|sorryAx|admit|axiom|opaque|unsafe|native_decide|implemented_by|extern|partial|Metric\.diam)\b/u);
      assert.equal(umbrella.filter(line => line === "import " + mod).length, 1);
      assert.deepEqual(Array.from(code.matchAll(/^(?:def|theorem|lemma|abbrev|structure) (\S+)/gmu),
        m => mod + "." + m[1]).concat(loopDeclarations(mod, code)).sort(), names(mod));
    }
    return code;
  }

  withTemporaryDirectory("qicn-research-", dir => {
    const git = (...args) => execFileSync("git", args, { cwd: dir, stdio: "pipe" });
    git("init", "--quiet");
    git("config", "core.autocrlf", "true");
    for (const file of Object.keys(pinned)) {
      const code = verifySource(file, read(file));
      fs.writeFileSync(path.join(dir, path.basename(file)), code);
      const mutated = Buffer.from(code);
      mutated[0] ^= 1;
      reject(() => verifySource(file, mutated));
      reject(() => verifySource(file, Buffer.from(code.replace("\n", "\r\n"))));
    }
    git("add", "--", ...Object.keys(pinned).map(f => path.basename(f)));
    git("checkout-index", "--prefix=windows/", "--all");
    for (const file of Object.keys(pinned)) {
      const bytes = fs.readFileSync(path.join(dir, "windows", path.basename(file)));
      assert.ok(bytes.includes("\r\n"));
      verifySource(file, bytes);
    }
  });


  const direct = new Set();
  const sources = new Map();
  for (const [lib, [count]] of Object.entries(counts)) {
    const files = fs.readdirSync(path.join(FRAMEWORK, "lean", lib), { recursive: true })
      .filter(f => f.endsWith(".lean")).map(f => path.join(lib, f));
    files.push(lib + ".lean");
    assert.equal(files.length, count);
    for (const file of files) {
      const source = path.join("lean", file);
      sources.set(file.slice(0, -5).split(path.sep).join("."), source);
      // Mixed EOL is possible in historical sources on an autocrlf checkout.
      const code = historical(source).replace(/\/-[\s\S]*?-\/|--[^\n]*/gu, "");
      for (const [, name] of code.matchAll(/^\s*(?:(?:public|private|meta)\s+)*import\s+(?:all\s+)?(Mathlib[\w.]*)\b/gmu)) {
        direct.add(name);
      }
    }
  }
  function imports(set) {
    assert.equal(set.size, 94);
    assert.equal(sha256([...set].sort().join("\n")), "275abda62fb9403544bacfdd4d99011bcf3b6b722c45cd73082b6016a0cf47a2");
  }
  imports(direct);
  reject(() => imports(new Set([...direct, "Mathlib.Other"])));
  reject(() => imports(new Set([...direct].slice(1))));
  reject(() => imports(new Set([...direct].slice(1).concat("Mathlib.Other"))));

  function totals(r) {
    assert.equal(r.verdict, "PASS");
    assert.equal(r.mode, "kernel-only");
    assert.match(r.lean_version, /^Lean \(version 4\.31\.0,/u);
    assert.deepEqual([r.historical_v2_declarations_audited, r.sorry, r.extra_axioms, r.modules.length],
      [audited, 0, 0, 138]);
    for (const [key, v] of Object.entries(BOUNDARY)) assert.equal(r[key], v);
    assert.deepEqual(new Set(r.modules.map(m => m.module)), new Set(sources.keys()));
    assert.deepEqual(Object.keys(r.libraries).sort(), Object.keys(counts));
    for (const [name, [n, pub, symbols]] of Object.entries(counts)) {
      const rows = r.modules.filter(m => m.library === name);
      const lib = r.libraries[name];
      assert.deepEqual([lib.modules, lib.source_files, lib.public_declarations, lib.kernel_symbols_audited],
        [n - 1, n, pub, symbols]);
      assert.equal(lib.aggregate_audited, true);
      assert.deepEqual(lib.axioms, ["Classical.choice", "Quot.sound", "propext"]);
      assert.equal(rows.length, n);
      for (const key of ["public_declarations", "kernel_symbols_audited"]) {
        assert.equal(rows.reduce((sum, m) => sum + m[key], 0), lib[key]);
      }
    }
  }

  function receipts(file) {
    const summary = readJson(file);
    assert.equal(summary.policy_boundary, boundary);
    totals(summary);
    for (const delta of [-1, 1]) {
      for (const lib of Object.keys(counts)) {
        for (const key of ["modules", "source_files", "public_declarations", "kernel_symbols_audited"]) {
          const wrong = structuredClone(summary);
          wrong.libraries[lib][key] += delta;
          reject(() => totals(wrong));
        }
      }
      for (const key of ["historical_v2_declarations_audited", "sorry", "extra_axioms"]) {
        reject(() => totals({ ...summary, [key]: summary[key] + delta }));
      }
      const modules = summary.modules.slice();
      if (delta < 0) modules.pop();
      else modules.push(modules[0]);
      reject(() => totals({ ...summary, modules }));
    }
    const hashes = new Map(summary.modules.map(m => [m.module, m.receipt_sha256]));
    const auditor = sha256(read("scripts/verify-lean.py"));
    for (const row of summary.modules) {
      const mod = row.module;
      assert.equal(row.cache_hit, false);
      const raw = fs.readFileSync(path.join(path.dirname(file), mod + ".receipt.json"));
      assert.equal(sha256(raw), row.receipt_sha256);
      const detail = JSON.parse(raw);
      assert.equal(detail.policy_boundary, boundary);
      for (const [key, v] of Object.entries(BOUNDARY)) assert.equal(detail[key], v);
      assert.equal(detail.source_sha256, sha256(read(sources.get(mod))));
      assert.equal(detail.auditor_sha256, auditor);
      assert.equal(detail.module, mod);
      assert.equal(detail.library, mod.split(".")[0]);
      assert.equal(detail.library, row.library);
      assert.equal(detail.mode, summary.mode);
      assert.equal(detail.lean_version, summary.lean_version);
      for (const [dep, hash] of Object.entries(detail.dependency_receipts)) assert.equal(hash, hashes.get(dep));
      const axioms = detail.axioms_by_declaration;
      assert.equal(detail.declarations.length, row.public_declarations);
      assert.equal(Object.keys(axioms).length, row.kernel_symbols_audited);
      assert.deepEqual([...new Set(Object.values(axioms).flat())].sort(), row.axioms);
      assert.ok(row.axioms.every(a => summary.libraries[row.library].axioms.includes(a)));
      if (Object.hasOwn(pinned, sources.get(mod).split(path.sep).join("/"))) {
        assert.deepEqual(detail.declarations.slice().sort(), names(mod));
        raw[0] ^= 1;
        reject(() => assert.equal(sha256(raw), row.receipt_sha256));
      }
    }
  }

  const python = process.env.QICN_LOTE_PYTHON || (process.platform === "win32" ? "python" : "python3");
  function invoke(args, status) {
    const child = run(python, args, FRAMEWORK, { ...process.env, PYTHONIOENCODING: "utf-8" });
    assert.equal(child.error, undefined);
    assert.equal(child.status, status, child.stderr);
    assert.equal(child.stderr, "");
    return child.stdout.replace(/\r\n/gu, "\n");
  }
  assert.equal(invoke(["-S", "-B", "-c", "print(chr(183))"], 0), "·\n");
  for (const file of Object.keys(pinned).filter(f => f.endsWith(".py"))) {
    assert.equal(invoke(["-S", "-B", file], 2), "BLOCKED_PYTHON_ENV\n");
  }
  let experiment = null;
  if (summary) receipts(summary);
  else {
    experiment = JSON.parse(invoke(["-B", test], 0));
    validate(experiment);
  }
  console.log(JSON.stringify({ verdict, direct_mathlib: direct.size, files: sources.size,
    audited: audit.length, checked_kernel: Boolean(summary), checked_experiment: !summary, crlf: true,
    rejected, experiment, boundary, ...BOUNDARY }));
}

module.exports = { researchGate, loopDeclarations };
