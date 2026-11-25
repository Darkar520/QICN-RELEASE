const fs = require("fs");
const path = require("path");

const ROOT = path.resolve(__dirname, "..");
const REGISTRY_PATH = path.join(ROOT, "docs", "PREDICTION_REGISTRY_v1.json");
const CANON_MAP_PATH = path.join(ROOT, "registry", "prediction-canon-map.json");

const PROSPECTIVE_FIELDS = [
  "Definición operativa",
  "Causalidad",
  "Unidad y dominio",
  "Estimador",
  "Incertidumbre",
  "Decisión",
  "Controles negativos",
  "Falsación",
];

function validateProspective(registry, contract, document) {
  const errors = [];
  if (contract.version !== "1.0.0" ||
      contract.status !== "method_defined_pending_campaign_calibration_and_freeze" ||
      contract.external_support_certified !== false) {
    errors.push("prospective preregistration must identify its version and pre-freeze status");
  }
  if (!Array.isArray(contract.predictions)) {
    return [...errors, "prospective predictions must be an array"];
  }

  const expected = new Set(registry.predictions.map(({ id }) => id));
  const seen = new Set();
  const sections = document.split(/^## /m).slice(1);
  for (const entry of contract.predictions) {
    const id = entry.prediction_id;
    if (!expected.has(id) || seen.has(id)) {
      errors.push("unknown or duplicate prospective ID " + id);
      continue;
    }
    seen.add(id);
    if (entry.anchor !== id.toLowerCase() || typeof entry.source_scope !== "string" ||
        !entry.source_scope.trim()) {
      errors.push(id + " has no valid prospective anchor or source scope");
    }
    const matching = sections.filter((section) => section.split(/\r?\n/, 1)[0].trim() === id);
    if (matching.length !== 1) {
      errors.push(id + " must have one prospective section");
      continue;
    }
    const lines = matching[0].split(/\r?\n/);
    for (const field of PROSPECTIVE_FIELDS) {
      const prefix = "- **" + field + ".** ";
      const contents = lines.filter((line) => line.startsWith(prefix) &&
        line.slice(prefix.length).trim());
      if (contents.length !== 1) {
        errors.push(id + " must declare exactly one nonempty " + field);
      }
    }
  }
  for (const id of expected) {
    if (!seen.has(id)) errors.push(id + " missing from prospective preregistration");
  }
  return errors;
}

function main() {
  const registry = JSON.parse(fs.readFileSync(REGISTRY_PATH, "utf8"));
  const canonMap = JSON.parse(fs.readFileSync(CANON_MAP_PATH, "utf8"));
  const preregById = new Map(canonMap.preregistration_files.map((entry) => [entry.prediction_id, entry]));
  const errors = [];
  registry.predictions.forEach((prediction) => {
    const prereg = preregById.get(prediction.id);
    if (!prereg) {
      errors.push(`${prediction.id}: missing preregistration map entry`);
      return;
    }
    const preregPath = path.join(ROOT, prereg.path);
    if (!fs.existsSync(preregPath)) {
      errors.push(`${prediction.id}: preregistration file not found at ${prereg.path}`);
    }
  });
  const prospective = canonMap.prospective_preregistrations;
  // Legacy policy maps remain usable when reproducing the historical routes.
  if (canonMap.policy_version === "1.2.0" || prospective) {
    const referencedPath = typeof prospective?.path === "string" ? prospective.path : "";
    const candidate = path.resolve(ROOT, referencedPath);
    const preregDir = path.join(ROOT, "docs", "preregistrations");
    const relative = path.relative(preregDir, candidate);
    if (!relative || relative.startsWith("..") || path.isAbsolute(relative) ||
        !fs.existsSync(candidate) || !fs.statSync(candidate).isFile()) {
      errors.push("prospective preregistration document must exist under docs/preregistrations");
    } else {
      errors.push(...validateProspective(registry, prospective, fs.readFileSync(candidate, "utf8")));
    }
  }
  if (errors.length > 0) {
    console.error(`[FAIL] preregistration coverage has ${errors.length} error(s):`);
    errors.forEach((error) => console.error(`- ${error}`));
    process.exit(1);
  }
  console.log(`[PASS] ${registry.predictions.length}/${registry.predictions.length} predictions have preregistration coverage.`);
  if (prospective) {
    console.log(`[PASS] ${prospective.predictions.length} prospective protocols contain all ${PROSPECTIVE_FIELDS.length} sections.`);
  }
}

if (require.main === module) main();

module.exports = { validateProspective };
