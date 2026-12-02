"use strict";

const { createHash } = require("node:crypto");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { spawnSync } = require("node:child_process");

const FRAMEWORK = path.resolve(__dirname, "../..");
const REPO = path.dirname(FRAMEWORK);
const BOUNDARY = Object.freeze({
  external_support_certified: false,
  external_holdout_used: false,
  human_review_signed: false
});

function sha256(bytes) {
  return createHash("sha256").update(bytes).digest("hex");
}

function readJson(file) {
  return JSON.parse(fs.readFileSync(file, "utf8"));
}

function lfText(bytes) {
  const text = bytes.toString("utf8");
  if (!Buffer.from(text).equals(bytes) || text.includes("\0")) return null;
  const lf = text.replace(/\r\n/g, "\n");
  if (lf.includes("\r")) return null;
  if (text.includes("\r\n") && /(?<!\r)\n/.test(text)) return null;
  return lf;
}

function normalizedMatch(bytes, expectedLf) {
  const lf = lfText(bytes);
  return lf !== null && sha256(lf) === expectedLf;
}

function run(executable, args, cwd = FRAMEWORK, env = process.env) {
  return spawnSync(executable, args, { cwd, env, encoding: "utf8", windowsHide: true, maxBuffer: 16 * 1024 * 1024 });
}

function npmRun(name, cwd = FRAMEWORK, env = process.env) {
  if (!/^[a-z0-9:-]+$/u.test(name)) throw new Error("Invalid npm script name.");
  if (process.env.npm_execpath?.endsWith(".js")) {
    if (process.platform === "win32" && process.env.npm_node_execpath) {
      return run(process.env.npm_node_execpath, [process.env.npm_execpath, "run", name], cwd, env);
    }
    return run(process.execPath, [process.env.npm_execpath, "run", name], cwd, env);
  }
  if (process.platform === "win32") return run(process.env.ComSpec || "cmd.exe", ["/d", "/s", "/c", "npm run " + name], cwd, env);
  return run("npm", ["run", name], cwd, env);
}

function processSummary(result, tail = 8) {
  return {
    exit: result.status,
    error: result.error?.code ?? result.signal ?? null,
    stdout_tail: (result.stdout ?? "").trim().split(/\r?\n/).filter(Boolean).slice(-tail),
    stderr_tail: (result.stderr ?? "").trim().split(/\r?\n/).filter(Boolean).slice(-tail)
  };
}

function withTemporaryDirectory(prefix, action) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), prefix));
  try {
    return action(root);
  } finally {
    fs.rmSync(root, { recursive: true });
  }
}

function withFrameworkSnapshot(label, action, source = FRAMEWORK) {
  return withTemporaryDirectory("qicn-" + label + "-", (dir) => {
    const snapshot = path.join(dir, "rigid-identity-framework");
    fs.cpSync(source, snapshot, {
      recursive: true,
      filter(file) {
        const local = path.relative(source, file).split(path.sep);
        if (local.some((name) => [".git", ".cache", ".lake", "_build", "build_logs", "node_modules", "__pycache__"].includes(name))) return false;
        if (local[0] === "monolithic" && local[1] === "build") return false;
        return !fs.lstatSync(file).isSymbolicLink();
      }
    });
    return action(snapshot);
  });
}

function parseFlags(argv, schema) {
  const options = {};
  for (const arg of argv) {
    const match = /^--([a-z][a-z0-9-]*)(?:=(.+))?$/u.exec(arg);
    const key = match?.[1];
    if (!key || !Object.hasOwn(schema, key) || Object.hasOwn(options, key)) {
      throw new Error("Unknown, malformed or duplicate option: " + arg);
    }
    const requiresValue = schema[key] === "value";
    if (requiresValue !== (match[2] !== undefined)) throw new Error("Invalid value for --" + key);
    options[key] = requiresValue ? match[2] : true;
  }
  return options;
}

module.exports = { FRAMEWORK, REPO, BOUNDARY, sha256, readJson, lfText, normalizedMatch,
  run, npmRun, processSummary, withTemporaryDirectory, withFrameworkSnapshot, parseFlags };
