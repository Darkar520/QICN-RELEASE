"use strict";

const schema = require("../../docs/protocols/paso4b-extension-v1.schema.json");
const { requireGate } = require("./common.cjs");

const matches = {
  object: value => value !== null && typeof value === "object" && !Array.isArray(value),
  array: Array.isArray,
  string: value => typeof value === "string",
  number: Number.isFinite,
  integer: Number.isSafeInteger
};

function issue(value, rule, at) {
  if (rule.$ref) {
    const resolved = schema.$defs[rule.$ref.replace("#/$defs/", "")];
    if (!resolved) throw new TypeError("Unresolved extension schema reference");
    return issue(value, resolved, at);
  }
  if ((rule.type && !matches[rule.type](value))
    || (Object.hasOwn(rule, "const") && value !== rule.const)
    || (rule.enum && !rule.enum.includes(value))) return at;
  if (typeof value === "number" && (value < rule.minimum || value > rule.maximum)) return at;
  if (typeof value === "string" && (value.length < rule.minLength
    || (rule.pattern && !new RegExp(rule.pattern, "u").test(value))
    || (rule.format === "date-time" && (!Number.isFinite(Date.parse(value))
      || new Date(value).toISOString() !== value)))) return at;
  if (Array.isArray(value)) {
    if (value.length < rule.minItems || value.length > rule.maxItems
      || (rule.uniqueItems && new Set(value).size !== value.length)) return at;
    if (rule.items) for (const [i, item] of value.entries()) {
      const invalid = issue(item, rule.items, at + "[" + i + "]");
      if (invalid) return invalid;
    }
  }
  if (matches.object(value)) {
    for (const key of rule.required ?? []) if (!Object.hasOwn(value, key)) return at + "." + key;
    const known = rule.properties ?? {};
    for (const [key, item] of Object.entries(value)) {
      if (Object.hasOwn(known, key)) {
        const invalid = issue(item, known[key], at + "." + key);
        if (invalid) return invalid;
      } else if (rule.additionalProperties === false) return at + "." + key;
    }
  }
  return null;
}

function validate(name, value) {
  const rule = schema.$defs[name];
  requireGate(rule, "BLOCKED_EXTENSION_SCHEMA", name);
  const invalid = issue(value, rule, name);
  requireGate(!invalid, "BLOCKED_EXTENSION_SCHEMA", invalid);
}

module.exports = { validate };
