"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { validateProspective } = require("./validate-preregistration-coverage");

const root = path.resolve(__dirname, "..");
const target = "docs/reports/PREREGISTRATION_COVERAGE_MATRIX.md";
const read = file => fs.readFileSync(path.join(root, file), "utf8");

function render() {
  const map = JSON.parse(read("registry/prediction-canon-map.json"));
  const prospective = map.prospective_preregistrations;
  const registry = JSON.parse(read("docs/PREDICTION_REGISTRY_v1.json"));
  const issues = validateProspective(registry, prospective, read(prospective.path));
  if (issues.length) throw Error(issues.join("\n"));
  const historical = new Map(map.preregistration_files.map(row => [row.prediction_id, row]));
  return ["# Preregistration Coverage Matrix v1.x", "",
    "Derived from `registry/prediction-canon-map.json`. Historical execution statuses retain their original scope. Prospective protocols are methods pending campaign calibration and freeze. external_support_certified=false.", "",
    "| Prediction | Historical preregistration | Historical status | Prospective protocol |", "| --- | --- | --- | --- |",
    ...prospective.predictions.map(row => {
      const prior = historical.get(row.prediction_id);
      return `| ${row.prediction_id} | [${path.posix.basename(prior.path)}](../../${prior.path}) | \`${prior.status}\` | [Protocol](../../${prospective.path}#${row.anchor}) |`;
    }), ""].join("\n");
}

if (require.main === module) fs.writeFileSync(path.join(root, target), render());
module.exports = { render };
