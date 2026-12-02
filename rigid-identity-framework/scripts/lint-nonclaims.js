const fs = require("node:fs");
const path = require("node:path");

const ROOT = path.resolve(__dirname, "..", "..");
const INNER = "rigid-identity-framework";
const SCOPES = [
  "docs",
  "release/GLOSSARY_CANONICAL.v1.md",
  INNER + "/docs",
  INNER + "/basecore",
  INNER + "/canonical_core_legacy",
  ...[
    "paper1", "paper2", "paper3", "paper4", "paper5_operational_consciousness",
    "paper6_predictions_falsation", "paper7_operational_life_subjecthood",
    "paper8_first_person_subjectivity", "paper9_phenomenal_bridge_organization",
    "paper10_external_adjudication", "paper_bridge_operational_subjecthood"
  ].map((dir) => INNER + "/" + dir)
];

const RISK = /\b(?:phe-?no-?menal[\s-]+consciousness|proof[\s-]+of[\s-]+consciousness|identity[\s-]+transfer|personal[\s-]+identity|moral[\s-]+status|human[\s-]+equivalence|biological[\s-]+life[\s-]+equivalence|external[\s-]+validation|WCAG[\s-]+AAA|monolithic[\s-]+compilation[\s-]+certification|phenomenal(?:ity|ly)?|conscious(?:ness)?|sentien(?:ce|t)|qualia|conciencia(?:\s+fenomenal)?|fenomenalidad|sintiencia|validaci[oó]n\s+externa)\b/giu;
const CLAUSE_END = /[;!?]|\.(?!\d)|\b(?:but|however|although|whereas|nevertheless|nonetheless|pero|aunque|sin embargo)\b|(?<!\bnot\s+)\byet\b|(?:,\s*|\band\s+)(?=(?:it|(?:this|the) (?:system|model|architecture|framework)|we)\s)|\band\s+(?=(?:exhibits|achieves|attains|demonstrates|provides|proves|yields|establishes|certifies|possesses|has|is|are)\b)/giu;
const NEGATION = /\b(?:no|not|never|neither|nor|cannot|without)\b/iu;
const NEGATED_CLAIM = /\b(?:does|do|did|will|would|can|could|may|might|must|should|is|are|was|were|has|have)\s+(?:\w+\s+){0,1}(?:not|never)(?:\s+yet)?\s*$|\b(?:cannot|sin|no)\s*$/iu;
const NEGATED_INFERENCE = /\b(?:(?:not|never|cannot)\s+(?:(?:by itself|automatically|alone)\s+)?(?:claim|assert|prove|demonstrate|establish|imply|show|provide|certify|mean|report|execute)|(?:makes?\s+)?no\s+(?:claim|proof|evidence|inference))\b/iu;
const OPEN_QUESTION = /\bwhether\b|\bremains? open\b/iu;
const PROHIBITED_EXAMPLE = /\b(?:added\s+)?prohibited claim\s*:/iu;
const CLAIM = /\b(?:yield(?:s|ed|ing)?|exhibit(?:s|ed|ing)?|achiev(?:e|es|ed|ing)|attain(?:s|ed|ing)?|establish(?:es|ed|ing)?|prov(?:e|es|ed|ing)|demonstrat(?:e|es|ed|ing)|certif(?:y|ies|ied|ying)|confirm(?:s|ed|ing)?|possess(?:es|ed|ing)?|provid(?:e|es|ed|ing)|show(?:s|ed|n|ing)?|instantiat(?:e|es|ed|ing)|acquir(?:e|es|ed|ing)|produc(?:e|es|ed|ing)|experienc(?:e|es|ed|ing)|feel(?:s|ing)?|felt|becom(?:e|es|ing)|became|generat(?:e|es|ed|ing)|creat(?:e|es|ed|ing)|has|have|had|is|are|was|were|demuestra|alcanza|exhibe|posee|certifica|produce|experimenta|siente|genera|crea|es|son)\b/giu;
const COMPLEMENT = /^(?:(?:a|an|the|its|a real|full|true|genuine|actual|human|phenomenal|positive|strong|weak|independent|scientific|validated|external|observable|intrinsic|literal|definitive|verified|evidenced|new|simulated|finally|indeed|already|clearly|actually|truly|genuinely|real|la|el|una|un|esta|su|evidence (?:of|for)|proof of|certificate of)\s+)*$/iu;
const MODIFIER = /\p{L}+(?:able|ible|ive|iva|ous|ic|ica|ly|mente)/u;
const QUALIFIERS = new RegExp(`^(?:[\\p{L}-]+\\s+){0,2}(?:${MODIFIER.source}\\s+){1,2}$`, "iu");
const COORDINATED_OBJECT = /^(?:[\p{L}-]+\s+){1,3}(?:and|y)\s+/iu;
const DIRECT_ACTION = /^(?:achiev|attain|establish|pro[vdu]|exhibit|yield|certif|possess|experienc|feel|felt|becom|became|generat|creat|demonstrat|demuestra|confirm|show|instantiat|acquir|alcanza|exhibe|posee|experimenta|siente|genera|crea)/iu;
const COPULA_OR_POSSESSION = /^(?:is|are|was|were|has|have|had|es|son)$/iu;
const CERTAINTY_ADVERBS = /^(?:(?:undeniably|indisputably|indubitably|unquestionably|unequivocally|certainly|indiscutiblemente|indudablemente|inequívocamente)\s+){1,2}/iu;
const PASSIVE = /^\s+(?:(?:is|are|was|were)\s+|(?:has|have)\s+(?:(?:\p{L}+ly|now)\s+){0,2}been\s+)(?:(?:\p{L}+ly|now)\s+){0,2}(?:achieved|attained|established|proven|proved|demonstrated|certified|confirmed|instantiated|acquired)\b/iu;
const OPERATIONAL = /\boperational[\s-]+(?:class[\s-]+of[\s-]+)?consciousness\b|\bqualia[\s-]+operacion(?:ales|al)\b|\boperational[\s-]+qualia\b|\bconciencia[\s-]+operacional\b/giu;
const EXAMPLE_MARKER = /\b(?:example of prohibited wording|prohibited example|verbatim quotation|negative control|fixture input|quoted excerpt)\b/iu;
const STRUCTURAL_LINE = /^\s*(?:[|#]|[-*+]\s|\d+[.)]\s|\x60{3}|~{3}|\\(?:item|begin|end|(?:sub)*section)\b)/u;
const MARKED_LIST = /^(?:#{1,6}\s+(?:Public claims prohibited|Prohibited claims)|(?:QICN|This (?:model|system)|We) (?:does|do) not (?:claim|assert) that:)$/iu;
const MARKED_FENCE = /^(?:Prohibited without further evidence|Verbatim prohibited examples):$/iu;
const TEX_MARKED_LIST = /^(?:(?:Conversely, )?statements of the following family are strictly prohibited|The following claim families remain strictly prohibited[^:]*|(?:Several|The following) stronger sentences remain unavailable):$/iu;
const TEX_LIST_START = /^\\begin\{(?:itemize|enumerate)\}/u;
const LIST_ITEM = /^\s*(?:[-*+]\s|\d+[.)]\s|\\item\b)/u;
const FENCE = /^\s*(?:\x60{3,}|~{3,})/u;

function listFiles(target, files = []) {
  if (!fs.existsSync(target)) return files;
  if (!fs.statSync(target).isDirectory()) {
    files.push(target);
    return files;
  }
  for (const entry of fs.readdirSync(target, { withFileTypes: true })) {
    const file = path.join(target, entry.name);
    if (entry.isDirectory() && !["node_modules", "_build", "build_logs", ".git"].includes(entry.name)) {
      listFiles(file, files);
    } else if (entry.isFile() && /\.(md|tex)$/i.test(entry.name)) {
      files.push(file);
    }
  }
  return files;
}

function clauses(line) {
  const spans = [];
  let start = 0;
  for (const match of line.matchAll(CLAUSE_END)) {
    spans.push({ start, text: line.slice(start, match.index) });
    start = match.index + match[0].length;
  }
  spans.push({ start, text: line.slice(start) });
  return spans;
}

function quotedExample(line, column) {
  if (!EXAMPLE_MARKER.test(line.slice(0, column))) return false;
  const spans = line.matchAll(/"[^"\r\n]+"|\x60[^\x60\r\n]+\x60|“[^”\r\n]+”|‘[^’\r\n]+’/gu);
  return Array.from(spans).some((part) => part.index < column && part.index + part[0].length > column);
}

function classification(clause, match, line, column) {
  const index = match.index;
  const end = index + match[0].length;
  const before = clause.slice(0, index);
  const after = clause.slice(end);
  if (quotedExample(line, column) || PROHIBITED_EXAMPLE.test(before)) return "quoted_example";
  for (const form of clause.matchAll(OPERATIONAL)) {
    if (form.index <= index && end <= form.index + form[0].length) return "operational_term";
  }
  if (OPEN_QUESTION.test(before) || /^\s+(?:\w+\s+){0,4}remains? open\b/iu.test(after)) return "open_question";
  const wordsBefore = before
    .replace(/\b(?:can't|can’t)\b/giu, "cannot")
    .replace(/\b(does|do|did|is|are|was|were|has|have|could|should|would)n['’]t\b/giu, "$1 not")
    .replace(/["“”'‘’\x60*]/gu, "")
    .replace(/\\(?:emph|textbf|textit|texttt)\{/gu, "");
  if (NEGATED_INFERENCE.test(wordsBefore)) return "negated_claim";
  const cues = Array.from(wordsBefore.matchAll(CLAIM));
  for (const cue of cues.reverse()) {
    const tail = wordsBefore.slice(cue.index + cue[0].length).trimStart();
    const preamble = wordsBefore.slice(0, cue.index);
    if (NEGATED_CLAIM.test(preamble) || NEGATION.test(tail) && /\b(?:claim|evidence|proof|ascribe|infer|assert|certify)\b/iu.test(tail)) return "negated_claim";
    if (/^(?:no|not|never|neither|nor|without)\b/iu.test(tail)) return "negated_claim";
    if (COMPLEMENT.test(tail)) return "assertion";
    if (COPULA_OR_POSSESSION.test(cue[0]) && CERTAINTY_ADVERBS.test(tail)
        && COMPLEMENT.test(tail.replace(CERTAINTY_ADVERBS, ""))) return "assertion";
    if (DIRECT_ACTION.test(cue[0])) {
      const object = tail.replace(COORDINATED_OBJECT, "");
      if (QUALIFIERS.test(object) || (object !== tail && COMPLEMENT.test(object))) return "assertion";
    }
  }
  if (PASSIVE.test(after)) return "assertion";
  if (NEGATION.test(before + after)) return "boundary_or_mention";
  return "mention";
}

function proseBlocks(text, source) {
  const blocks = [];
  let block = [];
  let previousQuote = false;
  let preparedList = false;
  let preparedFence = false;
  let literalFence = false;
  const flush = () => {
    if (block.length) blocks.push(block);
    block = [];
  };
  const lines = text.split(/\r?\n/);
  lines.forEach((raw, number) => {
    const line = source ? raw.replace(/(?<!\\)%.*/u, "") : raw;
    const quote = /^\s*>/u.test(line);
    if (!line.trim()) {
      flush();
      return;
    }
    const trim = line.trim();
    if (!source && FENCE.test(line)) {
      flush();
      literalFence = preparedFence && !literalFence;
      preparedFence = false;
      preparedList = false;
      return;
    }
    if (quote !== previousQuote || STRUCTURAL_LINE.test(line)) flush();
    if (source && preparedList && TEX_LIST_START.test(trim)) return;
    if (preparedList && !block.length && !LIST_ITEM.test(line)) preparedList = false;
    block.push({ text: line, number: number + 1, example: preparedList || literalFence });
    if (source ? TEX_MARKED_LIST.test(trim) : MARKED_LIST.test(trim)) {
      preparedList = true;
      flush();
    }
    preparedFence = !source && MARKED_FENCE.test(trim);
    if (/^\s*(?:[|#]|\x60{3}|~{3})/u.test(line)) flush();
    previousQuote = quote;
  });
  flush();
  return blocks;
}

function scanText(text, file) {
  const findings = [];
  for (const block of proseBlocks(text, file.endsWith(".tex"))) {
    const prose = block.map((line) => line.text).join("\n");
    const offsets = [];
    let nextOffset = 0;
    for (const line of block) {
      offsets.push(nextOffset);
      nextOffset += line.text.length + 1;
    }
    let lineIndex = 0;
    for (const clause of clauses(prose)) {
      for (const match of clause.text.matchAll(RISK)) {
        const offset = clause.start + match.index;
        while (lineIndex + 1 < offsets.length && offsets[lineIndex + 1] <= offset) lineIndex++;
        const line = block[lineIndex];
        const column = offset - offsets[lineIndex];
        findings.push({
          file, line: line.number, column: column + 1, term: match[0].replace(/\s+/gu, " "),
          classification: line.example ? "quoted_example" : classification(clause.text, match, line.text, column),
          context: line.text.trim()
        });
      }
    }
  }
  return findings;
}

function scanFile(filePath) {
  const file = path.relative(ROOT, filePath).split(path.sep).join("/");
  return scanText(fs.readFileSync(filePath, "utf8"), file).filter((item) => item.classification === "assertion");
}

function inventory(includeFindings = false) {
  const files = [...new Set(SCOPES.flatMap((scope) => listFiles(path.resolve(ROOT, scope))))].sort();
  const counts = {};
  const assertions = [];
  const findings = [];
  for (const file of files) {
    const relative = path.relative(ROOT, file).split(path.sep).join("/");
    for (const finding of scanText(fs.readFileSync(file, "utf8"), relative)) {
      counts[finding.classification] = (counts[finding.classification] ?? 0) + 1;
      if (includeFindings) findings.push(finding);
      if (finding.classification === "assertion") assertions.push(finding);
    }
  }
  const summary = { files_scanned: files.length, counts, assertions };
  return includeFindings ? { ...summary, scopes: SCOPES, findings } : summary;
}

function run(args = process.argv.slice(2)) {
  if (args.length === 1 && args[0] === "--inventory") {
    console.log(JSON.stringify(inventory(true), null, 2));
    return 0;
  }
  const supplied = args.length === 1 ? args[0].match(/^--file=(.+)$/) : null;
  if (args.length && !supplied) {
    console.error("Usage: node scripts/lint-nonclaims.js [--inventory | --file=<file>]");
    return 1;
  }
  const violations = supplied ? scanFile(path.resolve(supplied[1])) : inventory().assertions;
  for (const v of violations) console.error(v.file + ":" + v.line + ":" + v.column + ": " + v.term + " [" + v.context + "]");
  if (violations.length) {
    console.error("Non-claim lint: " + violations.length + " violation(s).");
    return 1;
  }
  console.log("Non-claim lint: 0 violations.");
  return 0;
}

if (require.main === module) {
  try {
    process.exitCode = run();
  } catch (error) {
    if (error.code !== "ENOENT") throw error;
    console.error("Input file not found.");
    process.exitCode = 1;
  }
}

module.exports = { run, scanFile, scanText };
