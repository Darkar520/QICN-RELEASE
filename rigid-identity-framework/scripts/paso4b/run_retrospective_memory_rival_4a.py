"""One sealed retrospective comparison on the immutable 4A experimental splits."""

import argparse
import hashlib
import importlib
import json
import math
import os
import shutil
import subprocess
import sys
import tempfile
import zipfile
from dataclasses import dataclass
from fractions import Fraction
from pathlib import Path, PurePosixPath

os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
import numpy as np

from retrospective_models import PREDICTORS, check, digest_arrays, fit_port_models, port_predictions, robot_fit, robot_predictions
from retrospective_statistics import contrast_statistics, exact_shift_interval

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
INNER = "rigid-identity-framework"
DOSSIER = f"{INNER}/docs/ai-platform-outputs/external-campaigns"
INVENTORY = ROOT / DOSSIER / "PASO_4B_1B_STRONG_MEMORY_RIVAL_2026-11-27" / "SHA256_PRE.json"
MODULES = {"cubespec": "run_paso4a_cubespec_fsm", "kuka": "run_paso4a_kuka_kr300",
           "gvt": "run_paso4a_f16_gvt"}
FLAGS = {"external_support_certified": False, "external_holdout_used": False}
ALPHA = Fraction(1, 40)

sys.path.insert(0, str(HERE.parent / "v2"))
from empirical_bernstein import interval


def sha(data):
    return hashlib.sha256(data).hexdigest()


def file_sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def git_blob(commit, relative):
    return subprocess.check_output(["git", "-C", str(ROOT), "show", f"{commit}:{relative}"])


def write_json(path, data):
    check(not path.exists(), "BLOCKED_RETROSPECTIVE_ALREADY_WRITTEN")
    with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", newline="\n",
                                     dir=path.parent, delete=False) as target:
        json.dump(data, target, ensure_ascii=False, sort_keys=True, indent=2, allow_nan=False)
        target.write("\n")
        target.flush()
        os.fsync(target.fileno())
    Path(target.name).rename(path)


def confined(root, relative):
    candidate = PurePosixPath(relative)
    check(not candidate.is_absolute() and ".." not in candidate.parts
          and ":" not in relative and "\\" not in relative, "BLOCKED_4A_MANIFEST_PATH")
    value = (root / Path(*candidate.parts)).resolve()
    check(value.is_relative_to(root), "BLOCKED_4A_MANIFEST_PATH")
    return value


def read_manifests(data_dir, archived, cases=None):
    snapshot = json.loads(INVENTORY.read_text(encoding="utf-8"))
    commit = snapshot["step_4a_commit"]
    verified = {}
    missing = []
    for relative, expected in snapshot["retrospective_manifest_sha256"].items():
        case = {"1": "cubespec", "2": "kuka", "3": "gvt"}[Path(relative).stem[-1]]
        if cases is not None and case not in cases:
            continue
        raw = git_blob(commit, relative)
        check(sha(raw) == expected, "BLOCKED_4A_MANIFEST_SHA256")
        manifest = json.loads(raw)
        check(manifest["schema"] == "qicn.paso4a-freeze-manifest.v1" and
              manifest["status"] == "SEALED_BEFORE_BLIND_TEST_ACCESS", "BLOCKED_4A_MANIFEST_SCHEMA")
        linked = []
        for row in manifest["files"]:
            name, digest, length = row["path"], row["sha256"], row["bytes"]
            if row["scope"] == "external_data":
                path = confined(data_dir, name) if data_dir else None
                if path is None or not path.is_file():
                    missing.append(case)
                    continue
                check(path.stat().st_size == length and file_sha(path) == digest, "BLOCKED_4A_DATA_SHA256")
            else:
                check(row["scope"] == "repo", "BLOCKED_4A_MANIFEST_SCHEMA")
                blob = git_blob(commit, name)
                if sha(blob) != digest:
                    # Match the sealed representation when Git stores portable line endings.
                    newline_variants = (blob.replace(b"\r\n", b"\n"),
                                        blob.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n"))
                    blob = next((variant for variant in newline_variants if sha(variant) == digest), blob)
                check(len(blob) == length and sha(blob) == digest, "BLOCKED_4A_ARCHIVE_SHA256")
                if name.endswith(".py"):
                    stage = confined(archived, Path(name).name)
                    if stage.exists():
                        check(file_sha(stage) == digest, "BLOCKED_4A_ARCHIVE_SHA256")
                    else:
                        stage.write_bytes(blob)
            linked.append({"scope": row["scope"], "path": name, "sha256": digest, "bytes": length})
        verified[case] = {"source_commit": commit, "manifest_sha256": expected, "files": linked}
    return verified, sorted(set(missing))


@dataclass(frozen=True)
class Block:
    id: str
    subset: str
    u: np.ndarray
    y: np.ndarray


def read_cube_train(path, module):
    u, y = [], []
    with np.load(path, allow_pickle=False) as dataset:
        noise = module.compute_train_noise_floor(dataset)["mean_nrmse_floor"]
        for level in module.LEVELS:
            urows, yrows = dataset[f"u_{level}_train"], dataset[f"y_{level}_train"]
            for realization in range(urows.shape[2]):
                for repeat in range(urows.shape[3]):
                    u.append(urows[:, :, realization, repeat])
                    y.append(yrows[:, :, realization, repeat])
    check(len(u) == 36, "BLOCKED_4A_FROZEN_SPLIT")
    return u, y, float(noise)


def cube_holdout(path, module):
    with np.load(path, allow_pickle=False) as dataset:
        for level in module.LEVELS:
            us, ys = dataset[f"u_{level}_test"], dataset[f"y_{level}_test"]
            for i in range(us.shape[2]):
                yield Block(f"{level}_R{i+1}", level,
                            us[:, :, i, :].transpose(0, 2, 1), ys[:, :, i, :].transpose(0, 2, 1))


def robot_tensor(value, width):
    runs = value.shape[1] // width
    return np.stack([value[:, i * width:(i + 1) * width].T for i in range(runs)])


def robot_split(path, module):
    data = module.load_mat5(path)
    u, y = (robot_tensor(data[name], module.K_LEN) for name in ("u_train", "y_train"))
    paired = module.extract_pairs_from_block_tensor(u)
    check(len(paired) == 32, "BLOCKED_4A_FROZEN_SPLIT")
    indices = [index for a, b, _ in paired[:18] for index in (a, b)]
    u_fit, y_fit = [u[index] for index in indices], [y[index] for index in indices]
    rms = np.mean([
        np.sqrt(np.mean((y[a, module.N_INIT:] - y[b, module.N_INIT:]) ** 2 / 2, axis=0))
        for a, b, _ in paired[:18]
    ], axis=0)
    epsilon = float(np.mean(rms / np.std(np.vstack([final[module.N_INIT:] for final in y_fit]), axis=0)))

    def heldout():
        u_test, y_test = (robot_tensor(data[name], module.K_LEN) for name in ("u_test", "y_test"))
        official = module.extract_pairs_from_block_tensor(u_test)
        check(len(official) == 3, "BLOCKED_4A_FROZEN_SPLIT")
        for subset, prefix, arms, pair_set in (
            ("blind_archive_holdout", "ARCHIVE", (u, y), paired[18:]),
            ("official_test", "OFFICIAL_TEST", (u_test, y_test), official),
        ):
            uu, yy = arms
            for number, (a, b, _) in enumerate(pair_set, 1):
                yield Block(f"{prefix}_PAIR_{number:02d}_R{a}_{b}", subset,
                            np.stack([uu[a], uu[b]], axis=1), np.stack([yy[a], yy[b]], axis=1))
    return u_fit, y_fit, epsilon, heldout


def unpack_csv(archive, filename, directory):
    check(Path(filename).name == filename, "BLOCKED_4A_MANIFEST_PATH")
    target = directory / filename
    suffix = "/BenchmarkData/" + filename
    names = [name for name in archive.namelist() if name.endswith(suffix)]
    check(len(names) == 1, "BLOCKED_4A_FROZEN_SPLIT")
    with archive.open(names[0]) as source:
        if target.exists():
            check(hashlib.file_digest(source, "sha256").hexdigest() == file_sha(target),
                  "BLOCKED_4A_DATA_SHA256")
        else:
            with tempfile.NamedTemporaryFile(dir=directory, delete=False) as sink:
                shutil.copyfileobj(source, sink)
            Path(sink.name).rename(target)
    return target


def gvt_split(path, module, output):
    training_dir = output / "archive-training"
    training_dir.mkdir(exist_ok=True)
    u, y = [], []
    with zipfile.ZipFile(path) as archive:
        for filename in module.TRAIN_MSINE_FILES:
            emissions, readings = module.load_f16_csv(unpack_csv(archive, filename, training_dir))
            u.extend(emissions.reshape(9, module.N_PER, 1)[2:])
            y.extend(readings.reshape(9, module.N_PER, 3)[2:])
        epsilon = float(module.compute_train_noise_floor(training_dir)["mean_nrmse_floor"])

    def heldout():
        directory = output / "archive-scoring"
        directory.mkdir(exist_ok=True)
        with zipfile.ZipFile(path) as archive:
            for block_id, filename, waveform, _ in module.BLIND_TEST_FILES:
                emissions, readings = module.load_f16_csv(unpack_csv(archive, filename, directory))
                if waveform == "multisine":
                    uu = emissions.reshape(9, module.N_PER, 1)[2:].transpose(1, 0, 2)
                    yy = readings.reshape(9, module.N_PER, 3)[2:].transpose(1, 0, 2)
                else:
                    uu, yy = emissions[:, None, :], readings[:, None, :]
                yield Block(block_id, waveform, uu, yy)
    return u, y, epsilon, heldout


def metric(y, estimate, start):
    observed = y[start:]
    proposed = estimate[start:]
    scales = np.std(observed, axis=0)
    check(np.all(scales > 0) and np.isfinite(proposed).all(), "BLOCKED_4A_SCORE_DOMAIN")
    squared = np.mean((observed - proposed) ** 2, axis=0)
    return {"nrmse": float(np.mean(np.sqrt(squared) / scales)),
            "mse": float(np.mean(squared)), "observed_variance": float(np.var(observed)),
            "prediction_variance": float(np.var(proposed))}


def summarize(records, epsilon):
    count = len(records)
    names = (*PREDICTORS, "ARX", "MEAN")
    mean = lambda values: math.fsum(values) / len(values)
    metrics = {name: {"nrmse": mean([row["loss"][name]["nrmse"] for row in records]),
                      "vr": 1 - mean([row["loss"][name]["mse"] for row in records])
                      / mean([row["loss"]["MEAN"]["mse"] for row in records]),
                      "prediction_variance_ratio": mean([row["loss"][name]["prediction_variance"] for row in records])
                      / mean([row["loss"][name]["observed_variance"] for row in records])}
               for name in names}
    opponents = ("M1", "M2")
    values = {name: [row["loss"][name]["nrmse"] - row["loss"]["QICN"]["nrmse"] for row in records]
              for name in opponents}
    comparisons = {name: contrast_statistics(values[name], ALPHA, epsilon, interval) for name in opponents}
    quality = {name: metrics[name]["vr"] >= 0.10 and metrics[name]["prediction_variance_ratio"] >= 0.10
               and metrics[name]["nrmse"] < min(metrics["ARX"]["nrmse"], metrics["MEAN"]["nrmse"])
               for name in opponents}
    competitive = [name for name in opponents if comparisons[name]["mean"] <= 0]
    distinct = all(quality.values()) and all(
        item["sign_flip"]["bounds"][0] is not None and item["sign_flip"]["bounds"][0] > 2 * epsilon
        and item["sign_flip"]["p_greater"] <= float(ALPHA)
        and item["eb_post_hoc"] is not None and item["eb_post_hoc"]["lower_bernstein"] > 0
        for item in comparisons.values()
    )
    subsets = sorted({row["subset"] for row in records})
    return {"n_blocks": count, "verdict": "RETROSPECTIVE_DISTINCTIVE_DIAGNOSTIC" if distinct
            else "NO_DISTINCTIVE_ADVANTAGE_OVER_MEMORY_RIVAL",
            "raw_ranking": "RIVAL_MATCHES_OR_EXCEEDS_QICN" if competitive else "QICN_LOWER_MEAN_NRMSE",
            "rivals_matching_or_exceeding": competitive, "quality": quality,
            "quality_verdict": "RIVALS_QUALIFIED" if all(quality.values()) else "BLOCKED_WEAK_MEMORY_RIVAL",
            "meter": "mean channelwise NRMSE by independent trajectory block",
            "metric": metrics, "epsilon_inst_from_archived_training": epsilon,
            "comparisons": comparisons, "by_subset": {subset: {name:
                mean([row["loss"][name]["nrmse"] for row in records if row["subset"] == subset]) for name in names}
                for subset in subsets}}


def report_receipt(report_path, case):
    report = json.loads(report_path.read_text(encoding="utf-8"))
    check(report["case"] == case and report["external_support_certified"] is False
          and report["external_holdout_used"] is False
          and report["freeze_sha256"] == file_sha(report_path.parent / "freeze.json")
          and report["n_blocks"] == {"cubespec": 9, "kuka": 17, "gvt": 6}[case],
          "BLOCKED_RETROSPECTIVE_REPORT_REPLAY")
    return {name: report[name] for name in ("verdict", "raw_ranking", "quality_verdict")} | {
        "report_sha256": file_sha(report_path)}


def keep_frozen_fit(output, current, prior_runner):
    freeze = output / "freeze.json"
    if freeze.exists():
        original = json.loads(freeze.read_text(encoding="utf-8"))
        entrypoint = "run_retrospective_memory_rival_4a.py"
        original_programs = original["program_sha256"]
        current_programs = current["program_sha256"]
        check(all(original_programs[name] == current_programs[name]
                  for name in current_programs if name != entrypoint),
              "BLOCKED_RETROSPECTIVE_FROZEN_PROGRAM")
        if original_programs[entrypoint] != current_programs[entrypoint]:
            check(prior_runner is not None and file_sha(prior_runner) == original_programs[entrypoint],
                  "BLOCKED_RETROSPECTIVE_FROZEN_PROGRAM")
        check(original == {**current, "program_sha256": original_programs},
              "BLOCKED_RETROSPECTIVE_FROZEN_FIT_REPLAY")
    else:
        write_json(freeze, current)
    digest = file_sha(freeze)
    marker = output / "scoring-started.json"
    expected_marker = {"freeze_sha256": digest, **FLAGS}
    if marker.exists():
        check(json.loads(marker.read_text(encoding="utf-8")) == expected_marker,
              "BLOCKED_RETROSPECTIVE_FROZEN_FIT_REPLAY")
        number = len(list(output.glob("recovery-*.json"))) + 1
        journal = output / "scored-blocks"
        count = len(list(journal.glob("*.json"))) if journal.exists() else 0
        write_json(output / f"recovery-{number:03}.json", {
            "freeze_sha256": digest, "replayed_fit_sha256": {
                name: item["fit_sha256"] for name, item in current["models"].items()},
            "persisted_scored_blocks_on_resume": count, "program_sha256": current["program_sha256"], **FLAGS})
    else:
        write_json(marker, expected_marker)
    return digest


def run_case(case, data_dir, archived, output, manifest, prior_runner=None):
    sys.path.insert(0, str(archived))
    module = importlib.import_module(MODULES[case])
    core = importlib.import_module("paso4a_core")
    if case == "cubespec":
        file = confined(data_dir, "fsm-benchmark-data/data/combined_data.npz")
        u, y, epsilon = read_cube_train(file, module)
        heldout = lambda: cube_holdout(file, module)
    elif case == "kuka":
        u, y, epsilon, heldout = robot_split(
            confined(data_dir, "kuka-kr300/extracted/inverse_identification_without_raw_data.mat"), module)
    else:
        u, y, epsilon, heldout = gvt_split(
            confined(data_dir, "f16-gvt/F16GVT_Files.zip"), module, output)
    if case == "kuka":
        fitted, arx, receipts, mean = robot_fit(module, core, u, y)
    else:
        plant, fitted, arx, receipts, mean = fit_port_models(core, module, u, y, balanced=case == "gvt")

    freeze_digest = keep_frozen_fit(output, {
        "schema": "qicn.paso4b.retrospective-freeze.v1", **FLAGS,
        "case": case, "manifest": manifest, "models": receipts, "alpha_each": str(ALPHA),
        "support": [-1, 1], "initializer_samples": module.N_INIT,
        "program_sha256": {name: file_sha(HERE / name) for name in (
            "run_retrospective_memory_rival_4a.py", "retrospective_models.py", "retrospective_statistics.py")}
    }, prior_runner)
    journal = output / "scored-blocks"
    journal.mkdir(exist_ok=True)
    records, forecast_digests = [], {}
    for index, block in enumerate(heldout()):
        checkpoint = journal / f"{index:04}.json"
        identity = {"freeze_sha256": freeze_digest, "block_id": block.id, "subset": block.subset,
                    "block_sha256": digest_arrays([block.u, block.y]), **FLAGS}
        if checkpoint.exists():
            cached = json.loads(checkpoint.read_text(encoding="utf-8"))
            check(all(cached.get(field) == value for field, value in identity.items()),
                  "BLOCKED_RETROSPECTIVE_CHECKPOINT")
            records.append({"block_id": block.id, "subset": block.subset, "loss": cached["loss"]})
            forecast_digests[block.id] = cached["forecasts"]
            continue
        if case == "kuka":
            n = block.u.shape[1]
            uu = [block.u[:, i, :] for i in range(n)]
            initial = [block.y[:module.N_INIT, i, :] for i in range(n)]
            predictions = {name: np.stack(vals, axis=1) for name, vals in
                           robot_predictions(module, core, fitted, arx, uu, initial, mean).items()}
        else:
            predictions = port_predictions(core, plant, fitted, arx, block.y[:module.N_INIT].copy(),
                                           block.u, module.N_INIT, mean)
        results = {name: metric(block.y, pred, module.N_INIT) for name, pred in predictions.items()}
        hashes = {name: digest_arrays([value]) for name, value in predictions.items()}
        write_json(checkpoint, {**identity, "loss": results, "forecasts": hashes})
        records.append({"block_id": block.id, "subset": block.subset, "loss": results})
        forecast_digests[block.id] = hashes
    check(len(records) == {"cubespec": 9, "kuka": 17, "gvt": 6}[case], "BLOCKED_4A_FROZEN_SPLIT")
    summary = summarize(records, epsilon)
    report = {"schema": "qicn.paso4b.retrospective-result.v1", **FLAGS,
              "evidence_label": "retrospective_archived_hardware_uncertified", "case": case,
              "freeze_sha256": freeze_digest, "n_train_trajectories": len(u), "models": receipts,
              "block_forecast_sha256": forecast_digests, "per_block": records, **summary}
    write_json(output / "report.json", report)
    return report_receipt(output / "report.json", case)


def self_test():
    all_positive = exact_shift_interval([0.1] * 8, ALPHA)
    check(all_positive["bounds"] == [0.1, 0.1] and all_positive["p_greater"] == 1 / 256,
          "BLOCKED_RETROSPECTIVE_SELF_TEST")
    short = exact_shift_interval([0.1] * 6, ALPHA)
    check(short["bounds"] == [None, None], "BLOCKED_RETROSPECTIVE_SELF_TEST")
    t = np.arange(16.0)
    for width, length, samples in [(3, 3, 16), (18, 6, 16), (1, 3, 16)]:
        u = np.repeat(t[:, None, None], width, axis=2)
        y = np.repeat(t[:, None, None], length, axis=2)
        block = Block("synthetic-pair", "synthetic-fixture", u, y)
        check(metric(block.y, block.y.copy(), 2)["nrmse"] == 0 and block.y.shape[0] == samples,
              "BLOCKED_RETROSPECTIVE_SELF_TEST")
    return {"verdict": "RETROSPECTIVE_FIXTURE_PASS", "evidence_label": "synthetic_shape_fixture", **FLAGS}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data-dir", default=os.environ.get("QICN_EXTERNAL_DATA_DIR"))
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--resume", action="store_true")
    parser.add_argument("--prior-runner", type=Path)
    args = parser.parse_args()
    output = args.output.resolve()
    check(not output.is_relative_to(ROOT) and output.parent.is_dir(),
          "BLOCKED_ISOLATED_OUTPUT_REQUIRED")
    if args.resume:
        check(output.is_dir() and not args.self_test and not (output / "summary.json").exists(),
              "BLOCKED_RETROSPECTIVE_RESUME")
    else:
        output.mkdir()
    if args.self_test:
        result = self_test()
    else:
        data_dir = Path(args.data_dir).resolve() if args.data_dir else None
        archive = output / "verified-archive-code"
        archive.mkdir(exist_ok=args.resume)
        manifests, missing = read_manifests(data_dir, archive)
        cases = {}
        for case in MODULES:
            if case in missing:
                cases[case] = {"verdict": "4A_HARDWARE_DATASETS_NOT_PRESENT_IN_SESSION"}
                continue
            directory = output / case
            directory.mkdir(exist_ok=args.resume)
            try:
                report = directory / "report.json"
                cases[case] = report_receipt(report, case) if report.exists() else run_case(
                    case, data_dir, archive, directory, manifests[case], args.prior_runner)
            except (ArithmeticError, KeyError, ValueError, OSError, np.linalg.LinAlgError) as error:
                status = str(error)
                cases[case] = {"verdict": status if status.startswith("BLOCKED_") else "BLOCKED_RETROSPECTIVE_EXECUTION",
                               "detail": status, "opened": (directory / "scoring-started.json").exists()}
        result = {"schema": "qicn.paso4b.retrospective-summary.v1", **FLAGS, "cases": cases,
                  "fixture_check": self_test()}
    write_json(output / "summary.json", result)
    print(json.dumps(result, ensure_ascii=False, allow_nan=False))
    return 2 if any(row["verdict"].startswith("BLOCKED_") for row in result.get("cases", {}).values()) else 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (ArithmeticError, KeyError, ValueError, OSError, subprocess.CalledProcessError) as error:
        print(json.dumps({"verdict": str(error) if str(error).startswith("BLOCKED_") else "BLOCKED_RETROSPECTIVE_INPUT",
                          "detail": str(error), **FLAGS}))
        raise SystemExit(2) from None
