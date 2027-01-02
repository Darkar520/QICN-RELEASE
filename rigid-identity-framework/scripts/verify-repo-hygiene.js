"use strict";

const POLICY_BOUNDARY = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false";

const fs = require("node:fs");
const path = require("node:path");
const { createHash } = require("node:crypto");
const assert = require("node:assert/strict");
const { sanitizeBuildLogTail } = require("./lib/sanitize-build-log");

const root = path.resolve(__dirname, "../..");
const inner = "rigid-identity-framework";
const reports = `${inner}/docs/reports`;
const coverage = `${inner}/docs/ai-platform-outputs/repair-plans/RUTA6_PAQUETE_LEAN_Y_MECANIZACION_2026-11-14`;
const machinePaths = /[a-z]:[\\/]+Users[\\/]+|\bAppData\b|OneDrive[\\/]+Escritorio|[a-z]:[\\/]+QICN-(?:PRESERVACION|LEAN)|\/mnt\/(?:e\/|qicn)/i;
const pathIsLocal = text => machinePaths.test(text);
const read = file => fs.readFileSync(path.resolve(root, file), "utf8");
const json = file => JSON.parse(read(file));
const exists = file => fs.existsSync(path.resolve(root, file));
const slash = file => file.split(path.sep).join("/");

function list(dir, predicate, recursive = true) {
  if (!exists(dir)) return [];
  return fs.readdirSync(path.resolve(root, dir), { withFileTypes: true }).flatMap(entry => {
    const name = `${dir}/${entry.name}`;
    if (entry.isSymbolicLink() || ["node_modules", ".lake", "__pycache__"].includes(entry.name)) return [];
    if (recursive && entry.isDirectory()) return list(name, predicate, recursive);
    return entry.isFile() && predicate(name) ? [name] : [];
  });
}

function prose(text) {
  return text.replace(/^[ \t]{0,3}(`{3,}|~{3,})[^\n]*\n[\s\S]*?^[ \t]{0,3}\1[ \t]*\r?$/gm, "")
    .replace(/<!--[^]*?-->/g, "");
}

function headingAnchors(text) {
  const anchors = new Set();
  const repetitions = new Map();
  for (const match of prose(text).matchAll(/^(?: {0,3}#{1,6}\s+(.+?)\s*#*\s*$|(.+)\r?\n(?:=+|-+)\s*$)/gm)) {
    const slug = (match[1] ?? match[2]).replace(/\[([^\]]+)\]\([^)]*\)/g, "$1").replace(/<[^>]+>/g, "")
      .trim().toLowerCase().replace(/[^\p{L}\p{M}\p{N}_\- ]/gu, "").replace(/ /g, "-");
    const count = repetitions.get(slug) ?? 0;
    anchors.add(count ? `${slug}-${count}` : slug);
    repetitions.set(slug, count + 1);
  }
  for (const match of text.matchAll(/<(?:a|span)\b[^>]*(?:id|name)=["']([^"']+)["']/gi)) anchors.add(match[1]);
  return anchors;
}

function checkLinks(file, text, load = read, has = exists) {
  const content = prose(text);
  const destinations = [];
  for (const match of content.matchAll(/\]\(\s*(?:<([^>]+)>|([^\s()]+(?:\([^()]*\)[^\s()]*)*))(?=[\s)])/g)) destinations.push(match[1] ?? match[2]);
  for (const match of content.matchAll(/^\s{0,3}\[[^\]]+\]:\s*(?:<([^>]+)>|(\S+))/gm)) destinations.push(match[1] ?? match[2]);
  for (const match of content.matchAll(/<a\s+[^>]*href=["']([^"']+)["']/gi)) destinations.push(match[1]);
  const problems = [];
  for (const href of new Set(destinations)) {
    if (/^(?:[a-z][a-z0-9+.-]*:|\/\/)/i.test(href)) continue;
    try {
      const [target, fragment] = href.split("#", 2);
      const decoded = decodeURIComponent(target.split("?")[0]);
      const resolved = decoded ? slash(decoded.startsWith("/") ? decoded.slice(1) : path.normalize(path.join(path.dirname(file), decoded))) : file;
      if (!has(resolved)) problems.push(`${file}: missing link ${href}`);
      else if (fragment && /\.md$/i.test(resolved) && !headingAnchors(load(resolved)).has(decodeURIComponent(fragment))) {
        problems.push(`${file}: missing anchor ${href}`);
      }
    } catch {
      problems.push(`${file}: invalid link ${href}`);
    }
  }
  return problems;
}

function checkCounts(text, fields) {
  return Object.entries(fields).filter(([label, count]) => !text.split(/\r?\n/).includes(`- ${label}: ${count}`))
    .map(([label, count]) => `expected ${label}: ${count}`);
}

function undocumented(leanReadme, modules) {
  return modules.filter(file => !leanReadme.includes(`](${file})`));
}

function audits() {
  const errors = [];
  const docs = ["README.md", "AGENTS.md", ...list("docs", file => /\.md$/.test(file), false),
    ...["README.md", "VERSION.md", "INSTRUCCIONES.md", "ROADMAP.md", "lean/README.md",
      "docs/protocols/EXTERNAL_EMPIRICAL_CAMPAIGN_MINIMAL.md", "docs/measurement_specs/RUNTIME_BINDING_GAP.md",
      "docs/preregistrations/FRONT_D_PROSPECTIVE_PROTOCOLS_v1.md"].map(file => `${inner}/${file}`)];
  const tex = ["basecore", ...fs.readdirSync(path.join(root, inner)).filter(name => /^paper(?:\d|_bridge)/.test(name)),
    "monolithic/preamble", "monolithic/build/sections"].flatMap(dir => list(`${inner}/${dir}`, file => /\.tex$/.test(file)));
  tex.push(`${inner}/monolithic/QICN_MONOLITHIC.tex`);
  const portable = ["README.md", `${inner}/README.md`, `${inner}/VERSION.md`, `${inner}/lean/README.md`, ...tex,
    `${inner}/docs/SEMANTIC_INFLATION_AUDIT_v40.md`, ...["MONOLITHIC_BUILD_REPORT.md", "THEOREM_ATLAS.md", "CORPUS_HEALTH_REPORT.md",
      "THEORY_DEPENDENCY_GRAPH_v1_REPORT.md", "PREREGISTRATION_COVERAGE_MATRIX.md"].map(file => `${reports}/${file}`),
    ...["scripts", `${inner}/scripts`].flatMap(dir => list(dir, file => /\.(?:js|cjs|mjs|py|ps1|sh)$/.test(file)))];
  for (const file of portable) {
    let source = read(file);
    if (file === "scripts/audit-public-release-reproducibility.cjs") {
      source = source.replace(/const localPathPatterns = \[[\s\S]*?\n\];/, block => block.replace(/[^\n]/g, " "));
    }
    for (const [i, line] of source.split(/\r?\n/).entries()) {
      const ownLiteral = file === `${inner}/scripts/verify-repo-hygiene.js`
        && /^(?:const machinePaths =|  const unsafe =|  assert\(!pathIsLocal\(sanitizeBuildLogTail\(")/.test(line);
      if (!ownLiteral && pathIsLocal(line)) errors.push(`${file}:${i + 1}: machine path`);
    }
  }
  for (const file of docs) errors.push(...checkLinks(file, read(file)));
  const payload = read(`${inner}/registry/theorems.jsonl`);
  const records = payload.trimEnd().split("\n").map(line => JSON.parse(line));
  const ids = new Set(records.map(row => row.id));
  if (ids.size !== records.length) errors.push("duplicate FCR IDs");
  for (const row of records) {
    if (row.proof === "proof_block_present_in_source" && row.proof_status === "heuristic") errors.push(`proof metadata contradiction: ${row.id}`);
    for (const dep of row.depends_on) if (!ids.has(dep)) errors.push(`unresolved dependency ${row.id} -> ${dep}`);
  }
  const total = records.length;
  const theorems = records.filter(row => row.type === "theorem").length;
  const proved = records.filter(row => row.epistemic_status === "proved").length;
  if (total !== 952 || theorems !== 164 || proved !== 386) errors.push(`v1 FCR counts ${total}/${theorems}/${proved}`);
  for (const [name, label] of [["THEOREM_ATLAS.md", "Total formal entries"], ["CORPUS_HEALTH_REPORT.md", "Formal registry entries"]]) {
    errors.push(...checkCounts(read(`${reports}/${name}`), { [label]: total, "Theorem entries": theorems, "Proved-status entries": proved })
      .map(error => `${name}: ${error}`));
  }
  errors.push(...checkCounts(read(`${reports}/THEORY_DEPENDENCY_GRAPH_v1_REPORT.md`), {
    "Registry entries total": total, "Theorem nodes": theorems, "Unresolved references": 0
  }));
  const prereg = `${reports}/PREREGISTRATION_COVERAGE_MATRIX.md`;
  if (read(prereg).replace(/\r\n/g, "\n") !== require("./report-preregistration-coverage").render()) {
    errors.push("preregistration coverage report differs from the active map");
  }
  errors.push(...checkLinks(prereg, read(prereg)));
  const digest = createHash("sha256").update(payload).digest("hex");
  const matrix = json(`${coverage}/COVERAGE_MATRIX_419.json`);
  if (matrix.registry_sha256 !== digest || !read(`${coverage}/COVERAGE_MATRIX_419.md`).includes(digest)) errors.push("coverage FCR digest mismatch");
  const modules = ["QICNLean.lean", ...list(`${inner}/lean/QICNLean`, file => /\.lean$/.test(file)).map(file => file.slice(`${inner}/lean/`.length))];
  if (modules.length !== 113) errors.push(`expected 113 Lean sources, found ${modules.length}`);
  for (const file of undocumented(read(`${inner}/lean/README.md`), modules)) errors.push(`undocumented Lean source ${file}`);
  const v2 = ["QICNLeanV2.lean", ...list(`${inner}/lean/QICNLeanV2`, file => /\.lean$/.test(file))];
  if (v2.length !== 25) errors.push(`expected 25 Lean V2 sources, found ${v2.length}`);
  const readme = read(`${inner}/lean/README.md`);
  for (const name of ["ConvexWipingOutGeometry", "EllipsoidSynchronization", "InvasivenessDualityAndNonlinearProbing",
    "NoisyM4Identifiability", "MultiRateSeparation", "C1WipingOutTrichotomy", "DestructiveReadoutAndAmortization",
    "PlasticDissipationIQC", "NonPassiveClosedLoopIQC",
    "RegionalIncrementalStop", "RobustForceSynthesis"]) {
    const file = `QICNLeanV2/${name}.lean`;
    if (!v2.includes(`${inner}/lean/${file}`) || !readme.includes(`](${file})`)) errors.push(`missing V2 link or source ${file}`);
  }
  return { pass: errors.length === 0, errors, totals: { portable_files: portable.length, link_documents: docs.length, fcr: total, theorems, proved, lean: modules.length } };
}

function selfTest() {
  const unsafe = "<C:/Users/example/MiKTeX/fonts/lmr10.pfb>\nOutput written on QICN_MONOLITHIC.pdf (454 pages, 3547825 bytes).";
  assert(pathIsLocal(unsafe));
  const safe = sanitizeBuildLogTail(unsafe);
  assert(!pathIsLocal(safe) && safe.includes("<TEXMF>/fonts/lmr10.pfb") && safe.includes("454 pages, 3547825 bytes"));
  assert(!pathIsLocal(sanitizeBuildLogTail("<C:/Us\ners/example/MiKTeX/fonts/lmr10.pfb>")));
  assert.equal(checkLinks("doc.md", "[broken](missing.md)", () => "", () => false).length, 1);
  const anchored = "[ok](#present)\n## Present";
  assert.equal(checkLinks("doc.md", anchored, () => anchored, () => true).length, 0);
  assert.equal(checkCounts("- Total formal entries: 921", { "Total formal entries": 952 }).length, 1);
  assert.deepEqual(undocumented("[A](A.lean)", ["A.lean", "B.lean"]), ["B.lean"]);
  return { pass: true, negative_controls: ["machine_path", "broken_link", "stale_count_or_orphan_module"] };
}

if (require.main === module) {
  const result = process.argv.includes("--self-test") ? selfTest() : audits();
  console.log(JSON.stringify({ ...result, policy_boundary: POLICY_BOUNDARY }, null, 2));
  if (!result.pass) process.exitCode = 1;
}
