"use strict";

const assert = require("node:assert/strict");
const { spawnSync } = require("node:child_process");
const { createHash } = require("node:crypto");
const { existsSync, readFileSync, readdirSync } = require("node:fs");
const { join, resolve } = require("node:path");

const inner = resolve(__dirname, "../..");
const leanSource = join(inner, "lean");
const dossier = join(inner, "docs/ai-platform-outputs/v2-foundations/PASO_5_V2_FOUNDATIONS_2026-11-27");
const declarations = [];
const leanModules = readdirSync(join(leanSource, "QICNLeanV2")).filter(file => file.endsWith(".lean"));
const digest = bytes => createHash("sha256").update(bytes).digest("hex");

function run(command, args, cwd) {
  const result = spawnSync(command, args, { cwd, encoding: "utf8", maxBuffer: 16 * 1024 * 1024 });
  if (result.error) throw result.error;
  if (result.status !== 0) {
    process.stdout.write(result.stdout);
    process.stderr.write(result.stderr);
    throw Error(command + " failed with status " + result.status);
  }
  if (result.stderr) process.stderr.write(result.stderr);
  return result.stdout;
}

function conservation() {
  const repo = resolve(inner, "..");
  const snapshot = JSON.parse(readFileSync(join(dossier, "SHA256_PRE.json"), "utf8"));
  for (const [group, files] of Object.entries(snapshot.groups)) {
    for (const [file, expected] of Object.entries(files)) {
      assert.equal(digest(readFileSync(join(repo, file))), expected, group + " " + file);
    }
  }
  for (const file of snapshot.absent) assert.equal(existsSync(join(repo, file)), false, file);
  const branches = {
    main: snapshot.base_commit,
    "exp/paso-4a-external-benchmarks": snapshot.step_4a_commit
  };
  for (const [branch, commit] of Object.entries(branches)) {
    assert.equal(run("git", ["rev-parse", "refs/heads/" + branch], repo).trim(), commit);
  }
  console.log(JSON.stringify({
    result: "PASS", external_support_certified: false,
    protection_counts: Object.fromEntries(Object.entries(snapshot.groups)
      .map(([name, items]) => [name, Object.keys(items).length])),
  }, null, 2));
}

function libraryCheck() {
  assert.deepEqual(leanModules.sort(), [
    "DeltaISS.lean", "EmpiricalBernstein.lean", "GlobalIdentifiabilityAndZonotopes.lean",
    "LureSmallGain.lean", "MultivariableStopPassivity.lean",
    "PassiveOpacityAndHomotopy.lean", "ProbingObstructions.lean",
    "PureIntegratorStopPassivity.lean", "StopPassivity.lean",
    "WassersteinMarkov.lean", "WipingOutAndSynchronization.lean"
  ]);
  const moduleFiles = leanModules.map(file => "QICNLeanV2/" + file);
  for (const file of ["QICNLeanV2.lean", ...moduleFiles]) {
    const source = readFileSync(join(leanSource, file), "utf8");
    assert.doesNotMatch(source, /\b(?:sorry|admit|axiom)\b/, file);
    const rules = [...source.matchAll(/^(?:noncomputable )?(?:theorem|def|abbrev|structure) (\w+)/gm)];
    const namespace = source.match(/^namespace (\S+)/m)?.[1];
    if (namespace) declarations.push(...rules.map(([, name]) => namespace + "." + name));
  }
  const audit = readFileSync(join(leanSource, "AuditQICNLeanV2.lean"), "utf8");
  assert.deepEqual([...audit.matchAll(/^#print axioms (\S+)/gm)].map(([, name]) => name).sort(),
    [...declarations].sort(), "Lean public declarations omitted from audit");
  const sources = ["lean-toolchain", "lakefile.toml", "lake-manifest.json",
    "QICNLeanV2.lean", ...moduleFiles, "AuditQICNLeanV2.lean"];
  const env = process.env;
  const lake = env.QICN_V2_LAKE || "lake";
  const wslDir = env.QICN_V2_WSL_LEAN_DIR;
  const stage = env.QICN_V2_LEAN_DIR || leanSource;
  const user = env.QICN_V2_WSL_USER ? ["-u", env.QICN_V2_WSL_USER] : [];
  const wsl = ["-d", env.QICN_V2_WSL_DISTRO || "Ubuntu", ...user, "--cd", wslDir, "--exec"];
  function stagedCommand(command, ...args) {
    return wslDir ? run("wsl.exe", [...wsl, command, ...args], leanSource) : run(command, args, stage);
  }
  if (wslDir) {
    const hashes = run("wsl.exe", [...wsl, "sha256sum", ...sources], leanSource).trim().split(/\r?\n/);
    assert.equal(hashes.length, sources.length);
    for (const [i, file] of sources.entries()) {
      assert.equal(hashes[i].split(/\s+/)[0], digest(readFileSync(join(leanSource, file))), file);
    }
  } else if (resolve(stage) !== leanSource) {
    for (const file of sources) {
      assert.equal(digest(readFileSync(join(stage, file))), digest(readFileSync(join(leanSource, file))), file);
    }
  }
  const version = stagedCommand(lake, "--version");
  assert.match(version, /Lean version 4\.31\.0\)/);
  process.stdout.write(version);
  process.stdout.write(stagedCommand(lake, "build", "QICNLeanV2"));
  const manifest = JSON.parse(readFileSync(join(leanSource, "lake-manifest.json"), "utf8"));
  const mathlib = manifest.packages.find(entry => entry.name === "mathlib");
  assert.equal(mathlib.inputRev, "v4.31.0");
  assert.equal(stagedCommand("git", "-C", ".lake/packages/mathlib", "rev-parse", "HEAD").trim(),
    mathlib.rev);
  const output = stagedCommand(lake, "env", "lean", "AuditQICNLeanV2.lean");
  process.stdout.write(output);
  const reported = new Map();
  for (const match of output.matchAll(/^'([^']+)' (does not depend on any axioms|depends on axioms: \[([^\]]*)\])/gm)) {
    const [, name, , list] = match;
    reported.set(name, list ? list.split(",").map(word => word.trim()) : []);
  }
  assert.deepEqual([...reported.keys()].sort(), declarations.sort(), "missing kernel output");
  for (const [name, axioms] of reported) {
    assert.ok(axioms.every(axiom => ["propext", "Classical.choice", "Quot.sound"].includes(axiom)), name);
  }
  console.log(JSON.stringify({
    lean_audited: reported.size,
    stop_passivity_audited: [...reported.keys()].filter(name => name.startsWith("QICNLeanV2.StopPassivity.")).length,
    stop_passivity_sha256: digest(readFileSync(join(leanSource, "QICNLeanV2/StopPassivity.lean"))),
    sorry: 0, extra_axioms: 0, external_support_certified: false, external_holdout_used: false
  }));
}

if (process.argv.includes("--conservation")) {
  conservation();
} else if (process.argv.includes("--lean-only")) {
  libraryCheck();
} else {
  const python = process.env.QICN_V2_PYTHON || (process.platform === "win32" ? "python" : "python3");
  assert.ok(existsSync(join(dossier, "V2_TO_PASO_4B_SPEC.md")));
  process.stdout.write(run(python, ["-B", "scripts/v2/run_bank.py"], inner));
  libraryCheck();
}
