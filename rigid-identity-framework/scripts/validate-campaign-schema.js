"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { stableJson } = require("./external-session-zero-adjudicator-v30");
const { DESIGN_V2, FILES, FILES_V2, RECORD_TYPES, readJson } = require("./lib/campaign-provenance");
const { evaluateCampaign } = require("./lib/external-campaign-kit");

const folder = path.join(__dirname, "..", "docs", "protocols");
const names = ["external-campaign-v1.schema.json", "external-campaign-v2.schema.json"];
const schemas = Object.fromEntries(names.map(name => [name, readJson(folder, name)]));
const checks = new Set(["$schema", "$defs", "$ref", "title", "description", "type", "properties", "required", "items",
  "format", "pattern", "additionalProperties", "minLength", "maxLength", "minProperties", "maxProperties", "minItems", "maxItems",
  "minimum", "maximum", "exclusiveMinimum", "exclusiveMaximum", "uniqueItems", "const", "enum", "if", "then", "else",
  "not", "oneOf", "anyOf", "allOf"]);

function resolve(ref, document) {
  const [file, pointer] = ref.split("#");
  const targetDoc = file || document;
  if (!Object.hasOwn(schemas, targetDoc) || (pointer && !pointer.startsWith("/"))) throw Error(`Unknown schema reference ${ref}`);
  const target = (pointer ? pointer.slice(1).split("/") : []).reduce((node, key) =>
    node?.[key.replaceAll("~1", "/").replaceAll("~0", "~")], schemas[targetDoc]);
  if (target === undefined) throw Error(`Unknown schema reference ${ref}`);
  return { document: targetDoc, schema: target };
}

function auditSchema(rule, document) {
  if (typeof rule === "boolean") return;
  if (!rule || typeof rule !== "object" || Array.isArray(rule)) throw Error(`Invalid subschema in ${document}`);
  for (const key of Object.keys(rule)) if (!checks.has(key)) throw Error(`Unsupported schema keyword ${key}`);
  if (rule.$ref) resolve(rule.$ref, document);
  if (rule.pattern) new RegExp(rule.pattern, "u");
  if (rule.format && rule.format !== "date-time") throw Error(`Unsupported string format ${rule.format}`);
  for (const sub of [...Object.values(rule.properties ?? {}), ...Object.values(rule.$defs ?? {}),
    ...[rule.additionalProperties, rule.items, rule.if, rule.then, rule.else, rule.not].filter(value => value !== undefined),
    ...[...(rule.oneOf ?? []), ...(rule.anyOf ?? []), ...(rule.allOf ?? [])]]) auditSchema(sub, document);
}

const object = value => value !== null && typeof value === "object" && !Array.isArray(value);
const typeMatches = { object, array: Array.isArray, boolean: value => typeof value === "boolean",
  string: value => typeof value === "string", number: Number.isFinite, integer: Number.isInteger, null: value => value === null };
const equal = (a, b) => stableJson(a) === stableJson(b);

// Evaluate the explicitly audited JSON Schema subset used by these two files.
function firstIssue(value, rule, document, at = "$", depth = 0) {
  if (depth > 160) throw Error("Schema evaluation depth exceeded");
  const descend = (input, sub, where = at, doc = document) => firstIssue(input, sub, doc, where, depth + 1);
  const failure = keyword => `${at} violates ${keyword}`;
  if (rule === true) return null;
  if (rule === false) return failure("false schema");
  if (rule.$ref) {
    const ref = resolve(rule.$ref, document);
    const result = descend(value, ref.schema, at, ref.document);
    if (result) return result;
  }
  if (rule.type && !(Array.isArray(rule.type) ? rule.type : [rule.type]).some(type => typeMatches[type](value))) return failure("type");
  if (Object.hasOwn(rule, "const") && !equal(rule.const, value)) return failure("const");
  if (rule.enum && !rule.enum.some(item => equal(item, value))) return failure("enum");
  if (rule.not !== undefined && !descend(value, rule.not)) return failure("not");
  if (rule.if !== undefined) {
    const branch = descend(value, rule.if) ? rule.else : rule.then;
    if (branch !== undefined) {
      const result = descend(value, branch);
      if (result) return result;
    }
  }
  for (const [name, predicate] of [["oneOf", n => n === 1], ["anyOf", n => n >= 1], ["allOf", (n, total) => n === total]]) {
    if (rule[name] && !predicate(rule[name].filter(sub => !descend(value, sub)).length, rule[name].length)) return failure(name);
  }
  if (Number.isFinite(value) && (value < rule.minimum || value > rule.maximum
    || value <= rule.exclusiveMinimum || value >= rule.exclusiveMaximum)) return failure("numeric range");
  if (typeof value === "string") {
    const length = [...value].length;
    if (length < rule.minLength || length > rule.maxLength) return failure("string length");
    if (rule.pattern && !RegExp(rule.pattern, "u").test(value)) return failure("pattern");
    if (rule.format === "date-time" && (!/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d+)?(?:Z|[+-]\d\d:\d\d)$/i.test(value)
      || !Number.isFinite(Date.parse(value)))) return failure("date-time");
  }
  if (Array.isArray(value)) {
    if (value.length < rule.minItems || value.length > rule.maxItems) return failure("array length");
    if (rule.uniqueItems && new Set(value.map(stableJson)).size !== value.length) return failure("uniqueItems");
    if (rule.items !== undefined) for (const [i, item] of value.entries()) {
      const result = descend(item, rule.items, `${at}[${i}]`);
      if (result) return result;
    }
  }
  if (object(value)) {
    const keys = Object.keys(value);
    if (keys.length < rule.minProperties || keys.length > rule.maxProperties) return failure("object size");
    for (const name of rule.required ?? []) if (!Object.hasOwn(value, name)) return `${at}.${name} is required`;
    for (const [key, item] of Object.entries(value)) {
      const sub = Object.hasOwn(rule.properties ?? {}, key) ? rule.properties[key] : rule.additionalProperties;
      if (sub === undefined) continue;
      const result = descend(item, sub, `${at}.${key}`);
      if (result) return result;
    }
  }
  return null;
}

function selfTest() {
  for (const name of names) auditSchema(schemas[name], name);
  const document = names[1];
  const validate = (value, def) => firstIssue(value, schemas[document].$defs[def], document);
  const score = { id: "a", unit: "volts normalized" };
  const audit = { source_id: "audit", detector_sha256: "a".repeat(64), rows: [{ id: "x", flagged: false }, { id: "y", flagged: true }] };
  assert.equal(validate(score, "schedule"), null);
  assert.equal(validate(audit, "leakAudit"), null);
  assert(validate({ ...score, extra: 1 }, "schedule"));
  assert(validate({ id: "a" }, "schedule"));
  assert(validate({ ...audit, detector_sha256: "not-a-hash" }, "leakAudit"));
  assert(validate({ ...audit, rows: [{ id: "x", flagged: 0 }, audit.rows[1]] }, "leakAudit"));
  assert(validate({ ...audit, rows: audit.rows.slice(1) }, "leakAudit"));
  return 5;
}

function validateDirectory(directory, trustPath) {
  const design = readJson(directory, "design.json");
  const v2 = design.schema === DESIGN_V2;
  const document = names[v2 ? 1 : 0];
  const files = Object.values(v2 ? FILES_V2 : FILES).flat();
  const trust = JSON.parse(fs.readFileSync(trustPath, "utf8"));
  const bundle = Object.fromEntries(files.map(name => [name, readJson(directory, name + ".json")]));
  bundle.records = RECORD_TYPES.map(phase => readJson(directory, phase + ".record.json"));
  bundle.trust = trust;
  const issue = firstIssue(bundle, schemas[document], document);
  if (issue) throw new Error(issue);
  const result = evaluateCampaign(directory, trust);
  if (result.blocking_reasons.length) throw Error(result.blocking_reasons.join(", "));
  return { schema: document, blocks: bundle.labels.blocks.length, external_support_certified: result.external_support_certified };
}

if (require.main === module) {
  const [directory, trust] = process.argv.slice(2);
  console.log(JSON.stringify({ schemas: names.length, rejected_shape_mutations: selfTest(),
    ...(directory ? validateDirectory(directory, trust ?? path.join(directory, "test-role-keys.json")) : {}) }));
}

module.exports = { selfTest, validateDirectory };
