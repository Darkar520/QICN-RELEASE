"use strict";

const assert = require("node:assert/strict");
const { readFileSync } = require("node:fs");
const path = require("node:path");
const { test } = require("node:test");
const { validateProspective } = require("./validate-preregistration-coverage");

const root = path.join(__dirname, "..");
const readJson = file => JSON.parse(readFileSync(path.join(root, file), "utf8"));
const registry = readJson("docs/PREDICTION_REGISTRY_v1.json");
const contract = readJson("registry/prediction-canon-map.json").prospective_preregistrations;
const document = readFileSync(path.join(root, contract.path), "utf8");

test("all active prediction IDs have one complete prospective protocol", () => {
  assert.equal(registry.predictions.length, 14);
  assert.deepEqual(validateProspective(registry, contract, document), []);
});

test("prospective integrity checks reject six ways to misrepresent coverage", () => {
  const omitted = { ...contract, predictions: contract.predictions.slice(1) };
  const duplicate = { ...contract, predictions: [...contract.predictions, contract.predictions[0]] };
  const wrongAnchor = structuredClone(contract);
  wrongAnchor.predictions[0].anchor = "missing-anchor";
  for (const [candidate, text, expected] of [
    [omitted, document, /missing from prospective/],
    [duplicate, document, /duplicate prospective ID/],
    [wrongAnchor, document, /no valid prospective anchor/],
    [{ ...contract, external_support_certified: true }, document, /pre-freeze status/],
    [contract, document.replace(/^- \*\*Causalidad\.\*\*.*\r?\n/m, ""), /nonempty Causalidad/],
    [contract, document + "\n## PRED-01\n", /one prospective section/]
  ]) {
    assert(validateProspective(registry, candidate, text).some(error => expected.test(error)));
  }
});
