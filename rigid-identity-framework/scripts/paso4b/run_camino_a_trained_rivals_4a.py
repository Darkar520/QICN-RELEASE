"""Seal both Camino A fits before a single evaluation of archived 4A blocks."""

import argparse
from fractions import Fraction
import importlib
import json
import math
import os
from pathlib import Path
import sys

os.environ["OPENBLAS_NUM_THREADS"] = "1"
sys.dont_write_bytecode = True
import numpy as np

from trained_closed_loop_rivals import (
    BUDGET, DESCRIPTIVE, FAMILIES, FLAGS, LEAK, MATCHES, NO_ADVANTAGE, STABILITY, WEAK, Blocked,
    Plant, assert_partition, fit_family, load_weights, require, rollout,
)
from retrospective_models import digest_arrays, fit_port_models, port_predictions
from retrospective_statistics import contrast_statistics
from run_retrospective_memory_rival_4a import (
    HERE, MODULES, ROOT, confined, cube_holdout, file_sha, gvt_split, interval, metric,
    read_cube_train, read_manifests, sha, write_json,
)


CASES = {"cubespec": 9, "gvt": 6}
ALPHA = Fraction(1, 60)
NAMES = ("QICN", *FAMILIES, "M1", "M2", "ARX", "MEAN")
EVIDENCE = "retrospective_archived_hardware_uncertified"
MISSING = "4A_HARDWARE_DATASETS_NOT_PRESENT_IN_SESSION"
REPLAY = "BLOCKED_CAMINO_A_FROZEN_REPLAY"
FILES = {
    "cubespec": "fsm-benchmark-data/data/combined_data.npz",
    "gvt": "f16-gvt/F16GVT_Files.zip",
}


def canonical_sha(content):
    return sha(json.dumps(content, ensure_ascii=False, sort_keys=True, separators=(",", ":"),
                          allow_nan=False).encode("utf-8"))


def read_json(file):
    return json.loads(file.read_text(encoding="utf-8"))


def bundle_programs():
    files = ("trained_closed_loop_rivals.py", "retrospective_models.py", "retrospective_statistics.py",
             "run_retrospective_memory_rival_4a.py", Path(__file__).name)
    return {name: file_sha(HERE / name) for name in files} | {
        "empirical_bernstein.py": file_sha(HERE.parent / "v2" / "empirical_bernstein.py")}


def roster(case, module):
    if case == "cubespec":
        ids = [f"TRAIN:{level}:R{r}:P{k}" for level in module.LEVELS for r in range(6) for k in range(2)]
        validation = [i for i, name in enumerate(ids) if ":R5:" in name]
        test_ids = [f"{level}_R{i + 1}" for level in module.LEVELS for i in range(3)]
        strata = {name: name.split("_")[0] for name in test_ids}
    else:
        ids = [f"TRAIN:{name}:P{k}" for name in module.TRAIN_MSINE_FILES for k in range(2, 9)]
        validation = list(range(7, 14))
        test_ids = [row[0] for row in module.BLIND_TEST_FILES]
        strata = {row[0]: row[3] for row in module.BLIND_TEST_FILES}
    selected = set(validation)
    training = [i for i in range(len(ids)) if i not in selected]
    assert_partition(ids, [ids[i] for i in training], [ids[i] for i in validation], test_ids)
    return ids, training, validation, test_ids, strata


def contraction_plant(core, module, u, y, balance):
    spec = module.FROZEN_CONFIG
    weights = [1 / float(np.sqrt(np.mean(x**2))) for x in u] if balance else None
    response = core.estimate_bla_frf(u, y, module.EXC_BINS, weights=weights)
    return core.fd_subspace_realize(response[module.EXC_BINS], module.FREQS_RAD,
                                    q=spec["q_subspace"], nx=spec["nx_total"])


def scales(u, y):
    return float(np.std(np.stack(y))), float(np.sqrt(np.mean(np.stack(u)**2)))


def frozen_new_digest(plant, trial):
    weights = load_weights(trial)
    return digest_arrays([plant.a, plant.b, plant.c, plant.d, [plant.sy, plant.su],
                          *[weights[k] for k in sorted(weights)]])


def prepare(case, data_dir, archived, target, manifest):
    sys.path.insert(0, str(archived))
    module = importlib.import_module(MODULES[case])
    core = importlib.import_module("paso4a_core")
    target.mkdir(exist_ok=True)
    archive = confined(data_dir, FILES[case])
    if case == "cubespec":
        u, y, epsilon = read_cube_train(archive, module)
        heldout = lambda: cube_holdout(archive, module)
    else:
        u, y, epsilon, heldout = gvt_split(archive, module, target)
    ids, ti, vi, test_ids, strata = roster(case, module)
    require(len(ids) == len(u) == len(y) and len(test_ids) == CASES[case], LEAK)
    baseline, fits, arx, receipts, mean = fit_port_models(core, module, u, y, balanced=case == "gvt")
    require(receipts["QICN"]["budget"]["param_count"] == BUDGET[case], "BLOCKED_MEMORY_RIVAL_BUDGET")
    full = Plant.prepare(baseline, *scales(u, y), module.N_INIT)
    metadata = {
        "schema": "qicn.camino-a.freeze.v1", **FLAGS, "evidence_label": EVIDENCE,
        "case": case, "manifest": manifest, "training_complete_sha256": digest_arrays([*u, *y]),
        "train_ids": [ids[i] for i in ti], "internal_validation_ids": [ids[i] for i in vi],
        "all_train_ids": ids, "blind_roster": test_ids, "strata": strata,
        "initializer_samples": module.N_INIT, "baseline_models": receipts,
        "arx_sha256": canonical_sha({k: v.tolist() if isinstance(v, np.ndarray) else v for k, v in arx.items()}),
        "mean_sha256": digest_arrays([mean]), "alpha_each": str(ALPHA), "eb_support": [-1, 1],
        "program_sha256": bundle_programs(), "numpy_version": np.__version__,
        "epsilon_inst": epsilon, "openblas_num_threads": 1,
    }
    file = target / "freeze.json"
    if file.exists():
        frozen = read_json(file)
        learned = frozen.pop("closed_loop_models")
        require(frozen == metadata and set(learned) == set(FAMILIES), REPLAY)
        for family, trial in learned.items():
            require(trial["fit_sha256"] == frozen_new_digest(full, trial)
                    and trial["param_count"] == full.corrected_count(load_weights(trial), BUDGET[case]), REPLAY)
    else:
        t_u, t_y = [u[i] for i in ti], [y[i] for i in ti]
        v_u, v_y = [u[i] for i in vi], [y[i] for i in vi]
        selection = Plant.prepare(contraction_plant(core, module, t_u, t_y, case == "gvt"),
                                  *scales(t_u, t_y), module.N_INIT)
        split_digest = canonical_sha({"fit": metadata["train_ids"], "tuning": metadata["internal_validation_ids"],
                                     "final": ids, "archive": metadata["training_complete_sha256"]})
        learned = {}
        for family in FAMILIES:
            learned[family] = fit_family(case, family, split_digest, (selection, t_u, t_y, v_u, v_y), (full, u, y))
            audit = learned[family]["training"]
            print(json.dumps({"stage": "model_fitted_from_training_only", "case": case, "family": family,
                              "fit_sha256": learned[family]["fit_sha256"], "internal_validation_loss":
                              audit["internal_validation_loss"], "epochs": audit["epochs"], **FLAGS}), flush=True)
        write_json(file, {**metadata, "closed_loop_models": learned})
    return core, module, baseline, fits, arx, mean, full, learned, epsilon, heldout, test_ids, strata


def means(rows):
    return {name: math.fsum(row["loss"][name]["nrmse"] for row in rows) / len(rows) for name in NAMES}


def decision(ranking, quality, inferential):
    competitive = [name for name in FAMILIES if ranking[name] <= ranking["QICN"]]
    all_qualified = all(quality.values())
    return {
        "verdict": DESCRIPTIVE if all_qualified and not competitive and inferential else NO_ADVANTAGE,
        "raw_ranking": MATCHES if competitive else DESCRIPTIVE if all_qualified else WEAK,
        "rivals_matching_or_exceeding": competitive,
        "quality_verdict": "RIVALS_QUALIFIED" if all_qualified else WEAK,
    }


def quality_rivals(values):
    return {name: values[name]["vr"] >= 0.10 and values[name]["prediction_variance_ratio"] >= 0.10
            and values[name]["nrmse"] < min(values["ARX"]["nrmse"], values["MEAN"]["nrmse"])
            for name in FAMILIES}


def summarize(records, epsilon):
    ranking = means(records)
    mean_error = math.fsum(row["loss"]["MEAN"]["mse"] for row in records)
    var = math.fsum(row["loss"]["MEAN"]["observed_variance"] for row in records)
    require(mean_error > 0 and var > 0, "BLOCKED_4A_SCORE_DOMAIN")
    metrics = {
        name: {"nrmse": ranking[name],
               "vr": 1 - math.fsum(row["loss"][name]["mse"] for row in records) / mean_error,
               "prediction_variance_ratio": math.fsum(row["loss"][name]["prediction_variance"]
                                                      for row in records) / var}
        for name in NAMES
    }
    comparisons = {}
    for name in FAMILIES:
        gaps = [row["loss"][name]["nrmse"] - row["loss"]["QICN"]["nrmse"] for row in records]
        comparisons[name] = {**contrast_statistics(gaps, ALPHA, epsilon, interval),
                             "qicn_won_blocks": sum(d > 0 for d in gaps), "rival_won_blocks": sum(d < 0 for d in gaps),
                             "tied_blocks": sum(d == 0 for d in gaps),
                             "better_mean_than_M1": ranking[name] < ranking["M1"],
                             "better_mean_than_M2": ranking[name] < ranking["M2"]}
    qualified = quality_rivals(metrics)
    def distinct(result):
        low = result["sign_flip"]["bounds"][0]
        eb = result["eb_post_hoc"]
        return (low is not None and low > 2 * epsilon and result["sign_flip"]["p_greater"] <= float(ALPHA)
                and eb is not None and eb["lower_bernstein"] > 0)
    by = lambda key: {group: means([row for row in records if row[key] == group])
                      for group in sorted({row[key] for row in records})}
    return {
        **decision(ranking, qualified, all(distinct(result) for result in comparisons.values())),
        "metric": metrics, "quality": qualified, "comparisons": comparisons,
        "by_subset": by("subset"), "by_force_or_amplitude": by("stratum"),
    }


def checked_record(path, freeze):
    content = read_json(path)
    record = content["record"]
    require(content["sha256"] == canonical_sha(record) and record["freeze_sha256"] == freeze,
            REPLAY, path.name)
    return record


def score(case, context, target, seal):
    core, module, baseline, fits, arx, mean, plant, learned, epsilon, heldout, test_ids, strata = context
    freeze = file_sha(target / "freeze.json")
    require(seal["freezes"][case] == freeze, REPLAY)
    journal = target / "scored-blocks"
    journal.mkdir(exist_ok=True)
    records = []
    for index, block in enumerate(heldout()):
        require(index < len(test_ids) and block.id == test_ids[index], LEAK, block.id)
        path = journal / f"{index:03}.json"
        identity = {"case": case, "freeze_sha256": freeze, "block_id": block.id, "subset": block.subset,
                    "stratum": strata[block.id], "block_sha256": digest_arrays([block.u, block.y]),
                    "total_samples": len(block.u), "prefix_samples": module.N_INIT, **FLAGS}
        if path.exists():
            record = checked_record(path, freeze)
            require(all(record.get(k) == v for k, v in identity.items()), REPLAY, block.id)
        else:
            prefix = block.y[:module.N_INIT].copy()
            prefix.flags.writeable = False
            predictions = port_predictions(core, baseline, fits, arx, prefix, block.u, module.N_INIT, mean)
            evidence = {}
            for name, trial in learned.items():
                pred, _, evidence[name] = rollout(plant, name, load_weights(trial), block.u, prefix)
                predictions[name] = np.concatenate((prefix, pred))
            require(set(predictions) == set(NAMES), REPLAY)
            record = {
                **identity, "loss": {name: metric(block.y, predictions[name], module.N_INIT) for name in NAMES},
                "forecast_sha256": {name: digest_arrays([pred]) for name, pred in predictions.items()},
                "rollout": evidence,
            }
            write_json(path, {"record": record, "sha256": canonical_sha(record)})
            print(json.dumps({"stage": "archived_block_scored", "case": case, "block": block.id,
                              "total_samples": len(block.u), **FLAGS}), flush=True)
        records.append(record)
    require(len(records) == len(test_ids) == CASES[case] and len(list(journal.glob("*.json"))) == len(records),
            LEAK)
    report = {"schema": "qicn.camino-a.result.v1", **FLAGS, "evidence_label": EVIDENCE, "case": case,
              "freeze_sha256": freeze, "blocks": len(records), "epsilon_inst_from_archive": epsilon,
              "per_block": records,
              "budget": {name: trial["param_count"] for name, trial in learned.items()} |
              {name: BUDGET[case] for name in ("QICN", "M1", "M2")} |
              {"ARX": int(np.asarray(arx["W"]).size) if "W" in arx else None, "MEAN": plant.c.shape[0]},
              **summarize(records, epsilon)}
    file = target / "report.json"
    if file.exists():
        require(read_json(file) == report, REPLAY)
    else:
        write_json(file, report)
    return {"report_sha256": file_sha(file), **{key: report[key] for key in (
        "verdict", "raw_ranking", "quality_verdict", "rivals_matching_or_exceeding")}}


def output_directory(path, resume):
    actual = path.expanduser().resolve()
    require(not actual.is_relative_to(ROOT), "BLOCKED_OUTPUT_INSIDE_REPOSITORY")
    if resume:
        require(actual.is_dir(), REPLAY)
    else:
        actual.mkdir(parents=True, exist_ok=False)
    return actual


def execute(data_dir, out):
    archive = out / "verified-archive-code"
    archive.mkdir(exist_ok=True)
    manifests, missing = read_manifests(data_dir, archive, CASES)
    if missing:
        from camino_a_controls import self_test
        report = {"verdict": MISSING, "missing_cases": missing, "fixture": self_test(), **FLAGS}
    else:
        contexts = {case: prepare(case, data_dir, archive, out / case, manifests[case]) for case in CASES}
        seal = {"schema": "qicn.camino-a.freeze-index.v1", **FLAGS, "freezes":
                {case: file_sha(out / case / "freeze.json") for case in CASES}}
        marker = out / "scoring-started.json"
        if marker.exists():
            require(read_json(marker) == seal, REPLAY)
        else:
            write_json(marker, seal)
        report = {"verdict": "TRAINED_CLOSED_LOOP_COMPARISON_COMPLETE", **FLAGS,
                  "cases": {case: score(case, contexts[case], out / case, seal) for case in CASES}}
    summary = out / "summary.json"
    if summary.exists():
        require(read_json(summary) == report, REPLAY)
    else:
        write_json(summary, report)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data-dir", type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--resume", action="store_true")
    tests = parser.add_mutually_exclusive_group()
    tests.add_argument("--self-test", action="store_true")
    tests.add_argument("--control")
    args = parser.parse_args()
    out = None
    try:
        require(not (args.resume and (args.self_test or args.control)), REPLAY)
        out = output_directory(args.output, args.resume)
        if args.self_test or args.control:
            from camino_a_controls import control, self_test
            result = self_test() if args.self_test else control(args.control)
            write_json(out / "result.json", result)
        else:
            setting = os.environ.get("QICN_EXTERNAL_DATA_DIR")
            data = args.data_dir or (Path(setting) if setting else None)
            result = execute(data.expanduser().resolve() if data else None, out)
        print(json.dumps(result, allow_nan=False), flush=True)
    except Blocked as err:
        result = {"verdict": err.reason, "detail": err.detail, **FLAGS}
        if out and not (out / "blocked.json").exists():
            write_json(out / "blocked.json", result)
        print(json.dumps(result, allow_nan=False), flush=True)
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
