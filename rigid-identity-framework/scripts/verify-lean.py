"""Verify the pinned Lean libraries in an isolated project snapshot."""
import argparse
from contextlib import ExitStack
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tempfile
import time
import tomllib

FRAMEWORK = Path(__file__).resolve().parents[1]
LIBRARIES = ("QICNLean", "QICNLeanV2")
VERSION = "4.31.0"
BOUNDARY = {
    "policy_boundary": "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false",
    "external_support_certified": False,
    "external_holdout_used": False,
    "human_review_signed": False,
}
ALLOWED_AXIOMS = {"propext", "Classical.choice", "Quot.sound"}
CONFIG = ("lean-toolchain", "lakefile.toml", "lake-manifest.json")
FORBIDDEN = re.compile(r"(?<![\w.])(?:_root_\.)?(sorry|sorryAx|admit|axiom|unsafe|partial)(?![\w.])")
IMPORT = re.compile(r"^\s*(?:(?:public|private|meta)\s+)*import\s+(?:all\s+)?([\w.]+)", re.M)
OOM = re.compile(r"internal panic: out of memory|std::bad_alloc|cannot allocate memory|out of memory", re.I)
AXIOMS = re.compile(r"^'([^\n]+?)' (?:does not depend on any axioms|depends on axioms:\s*\[([^\]]*)\])", re.M)

class AuditFailure(Exception):
    def __init__(self, kind, reason, exit_code=1, module=None):
        super().__init__(reason)
        self.kind = kind
        self.reason = reason
        self.exit_code = exit_code
        self.module = module

class CLI(argparse.ArgumentParser):
    def error(self, message):
        raise AuditFailure("CLI_ERROR", message)

def options(argv):
    parser = CLI(description=__doc__, allow_abbrev=False)
    parser.add_argument("--project", type=Path, default=FRAMEWORK / "lean")
    parser.add_argument("--packages-dir", type=Path)
    parser.add_argument("--prepare-packages-dir", type=Path, metavar="EXTERNAL_DIR",
                        help="Prepare or verify the pinned external Mathlib package cache")
    parser.add_argument("--kernel-only", action="store_true")
    parser.add_argument("--fetch-cache", action="store_true")
    parser.add_argument("--resume", action="store_true")
    parser.add_argument("--receipt-dir", type=Path)
    parser.add_argument("--libraries", default=",".join(LIBRARIES))
    parser.add_argument("--profile-module", action="append", default=[],
                        help="Record Lean profiler events while elaborating this module in kernel mode")
    args = parser.parse_args(argv)
    args.libraries = tuple(args.libraries.split(","))
    if (not set(args.libraries) <= set(LIBRARIES)
            or len(set(args.libraries)) != len(args.libraries)):
        parser.error("Expected a unique comma-separated selection of Lean libraries")
    if args.prepare_packages_dir and (args.resume or args.fetch_cache or args.packages_dir
                                      or args.kernel_only or args.profile_module):
        parser.error("--prepare-packages-dir cannot be combined with audit or cache-fetch switches")
    if args.resume and not args.receipt_dir:
        parser.error("--resume requires --receipt-dir")
    if args.resume:
        args.kernel_only = True
    if args.profile_module and not args.kernel_only:
        parser.error("--profile-module requires kernel-only compilation")
    if args.packages_dir and args.fetch_cache:
        parser.error("--fetch-cache requires an isolated dependency checkout")
    args.project = args.project.resolve()
    if args.receipt_dir:
        args.receipt_dir = external_path(args.receipt_dir, args.project)
    if args.prepare_packages_dir:
        target = external_path(args.prepare_packages_dir, args.project, "PACKAGES_INSIDE_REPOSITORY")
        if (FRAMEWORK.parent.is_relative_to(target) or args.project.is_relative_to(target)
                or (args.receipt_dir and args.receipt_dir.is_relative_to(target))):
            parser.error("Cache destination overlaps a project or receipt directory")
        args.prepare_packages_dir = target
    return args

def external_path(value, project, reason="RECEIPTS_INSIDE_REPOSITORY"):
    resolved = value.resolve()
    if resolved.is_relative_to(FRAMEWORK.parent) or resolved.is_relative_to(project):
        raise AuditFailure("CLI_ERROR", reason)
    return resolved

def digest(data):
    return hashlib.sha256(data).hexdigest()

def file_digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def dump(path, data):
    """Commit a receipt after the object and its audit have succeeded."""
    with tempfile.NamedTemporaryFile(dir=path.parent, mode="w", encoding="utf-8",
                                     delete=False) as stream:
        part = Path(stream.name)
        try:
            json.dump(data, stream, sort_keys=True, ensure_ascii=False, indent=2)
            stream.write("\n")
        except BaseException:
            stream.close()
            part.unlink(missing_ok=True)
            raise
    try:
        os.replace(part, path)
    finally:
        part.unlink(missing_ok=True)

def code_only(text):
    """Mask nested comments, string literals and escaped identifiers."""
    output = []
    depth, pos = 0, 0
    while pos < len(text):
        pair = text[pos:pos+2]
        if pair == "/-":
            depth += 1
            output.append("  ")
            pos += 2
        elif depth and pair == "-/":
            depth -= 1
            output.append("  ")
            pos += 2
        elif depth:
            output.append("\n" if text[pos] == "\n" else " ")
            pos += 1
        elif pair == "--":
            end = text.find("\n", pos)
            end = len(text) if end < 0 else end
            output.append(" " * (end - pos))
            pos = end
        elif text[pos] in {'"', '«'}:
            stop = '»' if text[pos] == '«' else '"'
            end = pos + 1
            while end < len(text) and text[end] != stop:
                end += 2 if stop == '"' and text[end] == "\\" else 1
            end = min(end + 1, len(text))
            output.append(re.sub(r"[^\n]", " ", text[pos:end]))
            pos = end
        else:
            output.append(text[pos])
            pos += 1
    return "".join(output)

def module_name(path):
    return ".".join(path.with_suffix("").parts)

def source_graph(project, libraries):
    sources = {}
    for library in LIBRARIES:
        root = Path(library + ".lean")
        candidates = [root, *(path.relative_to(project)
                              for path in sorted((project / library).rglob("*.lean")))]
        for path in candidates:
            if (project / path).is_file():
                sources[module_name(path)] = path
    depths = {}
    order = {}

    def visit(name):
        if name in order:
            return
        if name in depths or name not in sources:
            raise AuditFailure("PROOF_ERROR", "INVALID_PROJECT_IMPORT_GRAPH", module=name)
        depths[name] = True
        path = sources[name]
        raw = (project / path).read_bytes()
        code = code_only(raw.decode("utf-8-sig"))
        forbidden = FORBIDDEN.search(code)
        if forbidden:
            raise AuditFailure("PROOF_ERROR", "FORBIDDEN_LEAN_TOKEN_" + forbidden.group(1), module=name)
        imports = set(IMPORT.findall(code))
        project_imports = tuple(sorted(imp for imp in imports if imp.split(".")[0] in LIBRARIES))
        for dependency in project_imports:
            visit(dependency)
        order[name] = (path, raw, project_imports, imports - set(project_imports))
        del depths[name]

    for library in libraries:
        visit(library)
        absent = {name for name in sources if name.startswith(library + ".")} - set(order)
        if absent:
            raise AuditFailure("PROOF_ERROR", "UNREACHABLE_SOURCE", module=min(absent))
    return sources, order

def flags(values, prefix=""):
    for key, value in values.items():
        if isinstance(value, dict):
            yield from flags(value, prefix + key + ".")
        else:
            yield "-D" + prefix + key + "=" + (str(value).lower() if isinstance(value, bool) else str(value))

def failure_classification(code, output, default):
    if OOM.search(output):
        return "HOST_OOM_CONFIRMED"
    if code < 0 or 129 <= code <= 192 or re.search(r"terminated by signal [0-9]+", output, re.I):
        return "UNCLASSIFIED_SIGNAL_ABORT"
    return default

def run(command, cwd, env, log, *, module=None, kind="ENVIRONMENT_ERROR", profile=False):
    start = time.monotonic()
    time_bin = Path("/usr/bin/time")
    measured = profile and sys.platform.startswith("linux") and time_bin.is_file()
    prefix = [str(time_bin), "-v"] if measured else []
    with log.open("wb") as stream:
        child = subprocess.run([*prefix, *map(str, command)], cwd=cwd, env=env,
                               stdout=stream, stderr=subprocess.STDOUT)
    seconds = round(time.monotonic() - start, 6)
    output = log.read_text(encoding="utf-8", errors="replace")
    peak = re.search(r"Maximum resident set size \(kbytes\):\s*(\d+)", output) if measured else None
    if child.returncode:
        status = child.returncode
        classification = failure_classification(status, output, kind)
        code = 128 - status if status < 0 else status
        reason = "\n".join(output.splitlines()[:12])
        raise AuditFailure(classification, reason, code, module)
    if re.search(r"\bwarning: declaration uses 'sorry'", output):
        raise AuditFailure("PROOF_ERROR", "LEAN_REPORTED_ADMITTED_DECLARATION", module=module)
    return output, seconds, int(peak.group(1)) if peak else None

def audit_source(module):
    return f"""import {module}
import Lean.DeclarationRange
import Lean.Elab.BuiltinEvalCommand
import Lean.Elab.Print
open Lean Elab Command
set_option maxHeartbeats 0 in
run_cmd do
  let env ← getEnv
  let modules := env.allImportedModuleNames
  let target := {json.dumps(module, ensure_ascii=False)}
  let names := env.constants.fold (fun found name _ =>
    match env.getModuleIdxFor? name with
    | some i =>
      if toString modules[i.toNat]! == target && !name.isInternal && !isPrivateName name
      then found.push name else found
    | none => found) (#[] : Array Name)
  for name in names do
    if (← findDeclarationRangesCore? name).isSome then
      logInfo m!"QICN_SOURCE_DECL {{name}}"
    logInfo m!"QICN_PUBLIC_DECL {{name}}"
    elabCommand (← `(command| #print axioms $(mkIdent name):ident))
"""

def parse_axioms(output, module):
    public = re.findall(r"\bQICN_PUBLIC_DECL ([^\n]+)", output)
    declarations = sorted(set(re.findall(r"\bQICN_SOURCE_DECL ([^\n]+)", output)))
    reports = AXIOMS.findall(re.sub(r"^.*?:\d+:\d+: info:\s*", "", output, flags=re.M))
    axioms = {name: sorted(value.strip() for value in values.split(",") if value.strip())
              for name, values in reports}
    if len(reports) != len(public) or len(axioms) != len(public) or set(axioms) != set(public):
        raise AuditFailure("PROOF_ERROR", "AUDITED_SYMBOL_MISMATCH", module=module)
    if any(set(values) - ALLOWED_AXIOMS for values in axioms.values()):
        raise AuditFailure("PROOF_ERROR", "NONSTANDARD_AXIOM_DEPENDENCY", module=module)
    return declarations, axioms

def cache_entry(receipt, stored, expected):
    if not receipt.is_file() or not stored.is_file():
        return None
    raw = receipt.read_bytes()
    try:
        record = json.loads(raw)
        if any(record.get(key) != value for key, value in expected.items()):
            return None
        if record["olean_sha256"] != file_digest(stored):
            return None
        axioms = record["axioms_by_declaration"]
        if (not isinstance(axioms, dict)
                or any(set(values) - ALLOWED_AXIOMS for values in axioms.values())
                or not set(record["declarations"]) <= set(axioms)):
            return None
        return record, digest(raw)
    except (ValueError, TypeError, KeyError, AttributeError):
        return None

def snapshot_project(project, stage, sources):
    names = [*map(Path, CONFIG), *sources.values()]
    historical_audit = Path("AuditQICNLeanV2.lean")
    if (project / historical_audit).is_file():
        names.append(historical_audit)
    for name in names:
        data = (project / name).read_bytes()
        destination = stage / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(data)
        if file_digest(destination) != file_digest(project / name):
            raise AuditFailure("ENVIRONMENT_ERROR", "SOURCE_SNAPSHOT_SHA256_MISMATCH")

def mathlib_imports(order):
    return sorted({name for row in order.values() for name in row[3]
                   if name == "Mathlib" or name.startswith("Mathlib.")})

def require_toolchain(project):
    if (project / "lean-toolchain").read_text(encoding="utf-8").strip() != "leanprover/lean4:v" + VERSION:
        raise AuditFailure("ENVIRONMENT_ERROR", "LEAN_TOOLCHAIN_PIN_MISMATCH")

def manifest_pins(project):
    manifest = json.loads((project / "lake-manifest.json").read_bytes())
    if manifest.get("packagesDir", ".lake/packages") != ".lake/packages":
        raise AuditFailure("ENVIRONMENT_ERROR", "UNEXPECTED_MANIFEST_PACKAGES_DIR")
    pins = {}
    for package in manifest["packages"]:
        name, revision = package["name"], package["rev"]
        if (not re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_.-]*", name)
                or not re.fullmatch(r"[0-9a-f]{40}", revision)
                or name in pins):
            raise AuditFailure("ENVIRONMENT_ERROR", "INVALID_DEPENDENCY_PIN")
        pins[name] = revision
    return pins

def cache_problems(directory, pins, imports, env):
    if not directory.is_dir():
        return ["PACKAGES_DIRECTORY_MISSING"]
    problems = []
    for name, revision in pins.items():
        checkout = directory / name
        if checkout.is_symlink() or not (checkout / ".git").exists():
            problems.append("DEPENDENCY_CHECKOUT_MISSING_" + name)
            continue
        result = subprocess.run(["git", "-C", checkout, "rev-parse", "HEAD"], env=env,
                                capture_output=True, text=True)
        if result.returncode or result.stdout.strip() != revision:
            problems.append("DEPENDENCY_REV_MISMATCH_" + name)
    library = directory / "mathlib/.lake/build/lib/lean"
    for name in imports:
        if not (library / Path(*name.split(".")).with_suffix(".olean")).is_file():
            problems.append("MATHLIB_OBJECT_MISSING_" + name)
    return problems

def prepare_packages(args, receipts, report):
    target = args.prepare_packages_dir
    sources, order = source_graph(args.project, args.libraries)
    require_toolchain(args.project)
    pins = manifest_pins(args.project)
    imports = mathlib_imports(order)
    if imports and "mathlib" not in pins:
        raise AuditFailure("ENVIRONMENT_ERROR", "MATHLIB_NOT_PINNED")
    env = dict(os.environ, LEAN_NUM_THREADS="1", LC_ALL="C.UTF-8", GIT_OPTIONAL_LOCKS="0")
    env.pop("LEAN_PATH", None)
    if target.exists() and (not target.is_dir() or any(item.name not in pins for item in target.iterdir())):
        raise AuditFailure("CLI_ERROR", "PACKAGES_DIRECTORY_HAS_UNEXPECTED_CONTENTS")
    problems = cache_problems(target, pins, imports, env)
    if not problems:
        report["cache_status"] = "REUSED_VERIFIED"
    else:
        target.parent.mkdir(parents=True, exist_ok=True)
        # Stage beside the destination so publishing the verified directory is a rename.
        with tempfile.TemporaryDirectory(prefix=".qicn-packages-", dir=target.parent) as workspace:
            work = Path(workspace)
            stage = work / "project"
            stage.mkdir()
            snapshot_project(args.project, stage, sources)
            staged_packages = stage / ".lake/packages"
            if pins:
                version, _, _ = run([env.get("QICN_LEAN_EXE", "lean"), "--version"],
                                    stage, env, receipts / "prepare-toolchain.log")
                if not re.search(r"\bversion " + re.escape(VERSION) + r",", version):
                    raise AuditFailure("ENVIRONMENT_ERROR", "LEAN_VERSION_MISMATCH")
                env["MATHLIB_CACHE_DIR"] = str(work / "download-cache")
                # No bare cache get, which would fetch all of Mathlib.
                command = ["exe", "cache", "get", *imports] if imports else ["resolve-deps"]
                run([env.get("QICN_LAKE_EXE", "lake"), *command], stage, env,
                    receipts / "prepare-packages.log")
            else:
                staged_packages.mkdir(parents=True)
            if manifest_pins(stage) != pins:
                raise AuditFailure("ENVIRONMENT_ERROR", "DEPENDENCY_MANIFEST_CHANGED_DURING_PREPARATION")
            missing = cache_problems(staged_packages, pins, imports, env)
            if missing:
                raise AuditFailure("ENVIRONMENT_ERROR", "; ".join(missing))
            backup = work / "previous"
            if target.exists():
                target.rename(backup)
            try:
                staged_packages.rename(target)
            except OSError:
                if backup.exists():
                    backup.rename(target)
                raise
        report["cache_status"] = "PREPARED_VERIFIED"
    report.update(package_revisions=pins, mathlib_imports=imports)

def audit_project(args, receipts, work, report):
    stage = work / "project"
    stage.mkdir()
    sources, order = source_graph(args.project, args.libraries)
    profiled = set(args.profile_module)
    if not profiled <= set(order):
        raise AuditFailure("CLI_ERROR", "PROFILE_MODULE_NOT_IN_SELECTED_LIBRARIES")
    snapshot_project(args.project, stage, sources)
    require_toolchain(stage)
    env = dict(os.environ, LEAN_NUM_THREADS="1", LC_ALL="C.UTF-8")
    # Do not accept arbitrary project objects from the calling shell.
    env.pop("LEAN_PATH", None)
    lean = env.get("QICN_LEAN_EXE", "lean")
    lake = env.get("QICN_LAKE_EXE", "lake")
    version, _, _ = run([lean, "--version"], stage, env, receipts / "toolchain.log")
    if not re.search(r"\bversion " + re.escape(VERSION) + r",", version):
        raise AuditFailure("ENVIRONMENT_ERROR", "LEAN_VERSION_MISMATCH")
    lib_output, _, _ = run([lean, "--print-libdir"], stage, env, receipts / "libdir.log")
    libdir = Path(lib_output.strip())
    manifest = json.loads((stage / "lake-manifest.json").read_text(encoding="utf-8"))
    packages = manifest["packages"]
    mathlib_rev = next((p["rev"] for p in packages if p["name"] == "mathlib"), None)
    lake_dir = stage / ".lake"
    lake_dir.mkdir()
    if args.fetch_cache:
        imports = mathlib_imports(order)
        run([lake, "exe", "cache", "get", *imports], stage, env, receipts / "fetch-cache.log")
        packages_dir = lake_dir / "packages"
    else:
        packages_dir = (args.packages_dir or args.project / ".lake" / "packages").resolve()
        if packages and not args.kernel_only:
            linked_packages = lake_dir / "packages"
            if packages_dir.is_relative_to(FRAMEWORK.parent) or packages_dir.is_relative_to(args.project):
                shutil.copytree(packages_dir, linked_packages, symlinks=True)
                packages_dir = linked_packages
            else:
                try:
                    linked_packages.symlink_to(packages_dir, target_is_directory=True)
                except OSError as error:
                    if os.name != "nt" or error.winerror != 1314:
                        raise
                    shutil.copytree(packages_dir, linked_packages, symlinks=True)
                    packages_dir = linked_packages

    dep_dirs = []
    for package in packages:
        name = package["name"]
        checkout = packages_dir / name
        actual, _, _ = run(["git", "-C", checkout, "rev-parse", "HEAD"], stage, env,
                           receipts / ("pin-" + name + ".log"))
        if actual.strip() != package["rev"]:
            raise AuditFailure("ENVIRONMENT_ERROR", "DEPENDENCY_REV_MISMATCH_" + name)
        dep_dirs.append(checkout / ".lake/build/lib/lean")

    if args.kernel_only and not args.fetch_cache:
        missing = []
        for dependency in mathlib_imports(order):
            relative = Path(*dependency.split(".")).with_suffix(".olean")
            if not any((directory / relative).is_file() for directory in dep_dirs):
                missing.append(dependency)
        if missing:
            raise AuditFailure("ENVIRONMENT_ERROR", "MATHLIB_CACHE_INCOMPLETE: " + ", ".join(missing))

    lakefile = stage / "lakefile.toml"
    lean_options = list(flags(tomllib.loads(lakefile.read_text(encoding="utf-8")).get("leanOptions", {})))
    if args.kernel_only:
        objects = work / "objects"
        objects.mkdir()
    else:
        run([lake, "build", *args.libraries], stage, env, receipts / "lake-build.log",
            kind="PROOF_ERROR", profile=True)
        objects = lake_dir / "build/lib/lean"
    env["LEAN_PATH"] = os.pathsep.join(map(str, [objects, libdir, *dep_dirs]))
    persisted = receipts / "objects"
    persisted.mkdir(exist_ok=True)
    if persisted.resolve().parent != receipts:
        raise AuditFailure("CLI_ERROR", "SYMLINKED_RECEIPT_OBJECTS")
    compiled, refreshed = {}, set()
    audit_file = stage / "AuditGenerated.lean"
    base_key = {
        "lean_version": version.strip(), "lean_options_sha256": file_digest(lakefile),
        "mathlib_rev": mathlib_rev, "lake_manifest_sha256": file_digest(stage / "lake-manifest.json"),
        "auditor_sha256": file_digest(Path(__file__)),
        "mode": "kernel-only" if args.kernel_only else "lake-build",
    }
    report["lean_version"] = base_key["lean_version"]
    report["mode"] = base_key["mode"]
    for name, (source, raw, deps, _) in order.items():
        source_path = stage / source
        if file_digest(source_path) != digest(raw):
            raise AuditFailure("ENVIRONMENT_ERROR", "SOURCE_GRAPH_SNAPSHOT_MISMATCH", module=name)
        obj = objects / source.with_suffix(".olean")
        stored = persisted / (name + ".olean")
        receipt = receipts / (name + ".receipt.json")
        key = {
            **base_key, **BOUNDARY, "module": name, "library": source.parts[0].removesuffix(".lean"),
            "source_sha256": digest(raw), "dependency_receipts": {dep: compiled[dep] for dep in deps},
        }
        cache = None
        if args.resume and name not in profiled and not (set(deps) & refreshed):
            cache = cache_entry(receipt, stored, key)
        if cache is not None:
            record, receipt_hash = cache
            obj.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(stored, obj)
            if file_digest(obj) != record["olean_sha256"]:
                raise AuditFailure("ENVIRONMENT_ERROR", "CACHED_OBJECT_CHANGED_DURING_COPY", module=name)
        else:
            compile_seconds, compile_peak = None, None
            if args.kernel_only:
                obj.parent.mkdir(parents=True, exist_ok=True)
                profiler = ["-Dprofiler=true"] if name in profiled else []
                _, compile_seconds, compile_peak = run(
                    [lean, "-j", "1", *lean_options, *profiler, "-o", obj, source], stage, env,
                    receipts / (name + ".compile.log"), module=name, kind="PROOF_ERROR", profile=True)
            if not obj.is_file():
                raise AuditFailure("PROOF_ERROR", "COMPILED_OBJECT_MISSING", module=name)
            audit_file.write_text(audit_source(name), encoding="utf-8")
            output, audit_seconds, audit_peak = run(
                [lean, "-j", "1", audit_file.name], stage, env, receipts / (name + ".axioms.log"),
                module=name, kind="PROOF_ERROR", profile=True)
            declarations, axioms = parse_axioms(output, name)
            record = {
                **key, "olean_sha256": file_digest(obj), "declarations": declarations,
                "axioms_by_declaration": axioms, "compile_seconds": compile_seconds, "audit_seconds": audit_seconds,
                "compile_peak_rss_kb": compile_peak, "audit_peak_rss_kb": audit_peak,
                "peak_rss_kb": max((value for value in [compile_peak, audit_peak] if value is not None), default=None),
            }
            with tempfile.NamedTemporaryFile(dir=persisted, delete=False) as stream:
                part = Path(stream.name)
            try:
                shutil.copyfile(obj, part)
                os.replace(part, stored)
            finally:
                part.unlink(missing_ok=True)
            dump(receipt, record)
            receipt_hash = file_digest(receipt)
            refreshed.add(name)
        compiled[name] = receipt_hash
        report["modules"].append({
            "module": name, "library": key["library"], "cache_hit": cache is not None,
            "public_declarations": len(record["declarations"]),
            "kernel_symbols_audited": len(record["axioms_by_declaration"]),
            "axioms": sorted({axiom for values in record["axioms_by_declaration"].values() for axiom in values}),
            "peak_rss_kb": record["peak_rss_kb"], "receipt_sha256": receipt_hash,
        })

    historical_audit = stage / "AuditQICNLeanV2.lean"
    if "QICNLeanV2" in args.libraries and historical_audit.is_file():
        expected = set(re.findall(r"^#print axioms (\S+)", historical_audit.read_text(encoding="utf-8-sig"), re.M))
        actual = set()
        for row in report["modules"]:
            if row["library"] == "QICNLeanV2":
                record = json.loads((receipts / (row["module"] + ".receipt.json")).read_bytes())
                actual.update(record["axioms_by_declaration"])
        if not expected or not expected <= actual:
            raise AuditFailure("PROOF_ERROR", "HISTORICAL_V2_AUDIT_SYMBOL_MISMATCH")
        report["historical_v2_declarations_audited"] = len(expected)

    for library in args.libraries:
        rows = [row for row in report["modules"] if row["library"] == library]
        report["libraries"][library] = {
            "modules": sum(row["module"] != library for row in rows),
            "source_files": len(rows),
            "aggregate_audited": any(row["module"] == library for row in rows),
            "public_declarations": sum(row["public_declarations"] for row in rows),
            "kernel_symbols_audited": sum(row["kernel_symbols_audited"] for row in rows),
            "axioms": sorted({axiom for row in rows for axiom in row["axioms"]}),
        }

def wsl_command(args):
    env = os.environ
    command = ["wsl.exe"]
    if env.get("QICN_V2_WSL_DISTRO"):
        command.extend(["-d", env["QICN_V2_WSL_DISTRO"]])
    if env.get("QICN_V2_WSL_USER"):
        command.extend(["-u", env["QICN_V2_WSL_USER"]])
    command.append("--exec")

    def translate(path):
        child = subprocess.run([*command, "wslpath", "-a", "-u", path.resolve().as_posix()],
                               capture_output=True, text=True, encoding="utf-8")
        if child.returncode or not child.stdout.strip().startswith("/"):
            raise AuditFailure("ENVIRONMENT_ERROR", "WSL_PATH_TRANSLATION_FAILED")
        return child.stdout.strip()

    lake = env["QICN_V2_LAKE"]
    lean = env.get("QICN_V2_LEAN") or str(PurePosixPath(lake).with_name("lean"))
    packages = (translate(args.packages_dir) if args.packages_dir
                else env["QICN_V2_WSL_LEAN_DIR"].rstrip("/") + "/.lake/packages")
    launch = [
        *command, "env", "QICN_LEAN_EXE=" + lean, "QICN_LAKE_EXE=" + lake,
        "python3", "-B", translate(Path(__file__)), "--project", translate(args.project),
        "--libraries=" + ",".join(args.libraries),
    ]
    if args.prepare_packages_dir:
        launch.extend(["--prepare-packages-dir", translate(args.prepare_packages_dir)])
    elif not args.fetch_cache:
        launch.extend(["--packages-dir", packages])
    if args.receipt_dir:
        launch.extend(["--receipt-dir", translate(args.receipt_dir)])
    for module in args.profile_module:
        launch.extend(["--profile-module", module])
    for flag in ("kernel_only", "resume", "fetch_cache"):
        if getattr(args, flag):
            launch.append("--" + flag.replace("_", "-"))
    return launch

def main(argv):
    report = {"verdict": "FAIL", "libraries": {}, "modules": [], **BOUNDARY}
    code = 1
    try:
        args = options(argv)
        native_override = os.getenv("QICN_LEAN_EXE") and os.getenv("QICN_LAKE_EXE")
        wsl_enabled = os.getenv("QICN_V2_WSL_LEAN_DIR") and os.getenv("QICN_V2_LAKE")
        if os.name == "nt" and wsl_enabled and not native_override:
            child = subprocess.run(wsl_command(args), capture_output=True, text=True, encoding="utf-8")
            try:
                wsl_report = json.loads(child.stdout)
            except json.JSONDecodeError:
                classification = failure_classification(child.returncode, child.stderr, "ENVIRONMENT_ERROR")
                raise AuditFailure(classification, "WSL_AUDITOR_DID_NOT_EMIT_JSON", child.returncode or 1)
            print(json.dumps(wsl_report, ensure_ascii=True))
            return child.returncode
        with ExitStack() as stack:
            parent = external_path(Path(tempfile.gettempdir()), args.project)
            work = Path(stack.enter_context(tempfile.TemporaryDirectory(prefix="qicn-lean-", dir=parent)))
            receipts = args.receipt_dir or work / "receipts"
            receipts.mkdir(parents=True, exist_ok=True)
            if args.prepare_packages_dir:
                prepare_packages(args, receipts, report)
                report["verdict"] = "PASS"
            else:
                audit_project(args, receipts, work, report)
                report.update(verdict="PASS", sorry=0, extra_axioms=0)
            dump(receipts / "summary.json", report)
        code = 0
    except AuditFailure as error:
        report.update(failure_classification=error.kind, reason=error.reason, failed_module=error.module)
        code = error.exit_code
    except (OSError, ValueError, KeyError) as error:
        report.update(failure_classification="ENVIRONMENT_ERROR", reason=str(error))
    print(json.dumps(report, ensure_ascii=True))
    return code

if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
