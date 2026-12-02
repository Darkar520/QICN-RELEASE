"""Retrospective identification, fixed archived rosters, dual-track rivals, and controls."""
import argparse
from dataclasses import asdict
from fractions import Fraction
import importlib
import json
import math
import os
from pathlib import Path
import subprocess
import sys
os.environ["OPENBLAS_NUM_THREADS"] = "1"
try:
    import numpy as np
    from campaign_recurrent import Design, FLAGS, SEEDS, check_gradient, design, fit_seed, forward
    import campaign_residual as residual_model
    from retrospective_models import digest_arrays, fit_port_models, port_predictions
    from retrospective_statistics import exact_shift_interval
    from run_camino_a_trained_rivals_4a import (CASES, FILES, MODULES, contraction_plant, roster, scales,
                                               cube_holdout, gvt_split, read_cube_train, read_manifests)
    from run_retrospective_memory_rival_4a import file_sha, metric, write_json
    from trained_closed_loop_rivals import BUDGET, Blocked, Plant, require
except ModuleNotFoundError as error:
    if __name__ != "__main__" or (error.name or "").split(".")[0] not in {"jax", "jaxlib", "numpy", "scipy"}:
        raise
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2) from None

LABEL = "retrospective_archived_hardware_uncertified"
BOUNDARY = dict(evidence_label=LABEL, **FLAGS)
FAMILIES = ("gru", "leaky", "narx")
HERE = Path(__file__).resolve().parent
CONTROLS = {
    "budget": "BLOCKED_MEMORY_RIVAL_BUDGET",
    "leak": "BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING",
    "steps": "BLOCKED_INSUFFICIENT_EFFECTIVE_OPTIMIZATION",
    "adjoint": "BLOCKED_ADJOINT",
    "replay": "BLOCKED_CAMINO_A2_REPLAY",
}


def persist(path, value):
    if path.exists():
        require(json.loads(path.read_bytes()) == value, "BLOCKED_CAMINO_A2_REPLAY", path.name)
    else:
        write_json(path, value)


def linear(core, plant, u, prefix):
    matrices = [plant[k] for k in ("A", "B", "C", "D")]
    x0 = core.fit_x0_batch(*matrices, u[:len(prefix)], prefix)
    return core.sim_ss_batch(*matrices, u, x0)


def linear_cost(plant):
    nx = plant["A"].shape[0]
    q = plant["B"].shape[1]
    p = plant["C"].shape[0]
    ops = (nx * (2 * nx - 1) + nx * (2 * q - 1) + nx
           + p * (2 * nx - 1) + p * (2 * q - 1) + p)
    return {
        "effective_parameters": int(sum(plant[k].size for k in ("A", "B", "C", "D"))),
        "state_dim": int(nx),
        "ops_per_step": int(ops),
    }


def arx_cost(arx, q, p):
    w = np.asarray(arx["W"])
    feat = w.shape[0]
    return {
        "effective_parameters": int(w.size),
        "state_dim": int(feat),
        "ops_per_step": int(p * (2 * feat)),
    }


def fixed_windows(u, y, indices, n, horizon, windows):
    batch = []
    for idx in indices:
        available = len(u[idx]) - n - horizon
        require(available >= 0, "BLOCKED_TRAINING_WINDOW")
        for start in np.linspace(0, available, windows + 2, dtype=int)[1:-1]:
            batch.append((u[idx][start:start + n + horizon], y[idx][start:start + n + horizon]))
    return tuple(np.stack(group, axis=1) for group in zip(*batch))


def programs():
    return {s: file_sha(HERE / s) for s in (
        "campaign_recurrent.py", "campaign_residual.py", Path(__file__).name,
        "retrospective_models.py", "run_camino_a_trained_rivals_4a.py",
        "run_retrospective_memory_rival_4a.py", "retrospective_statistics.py",
    )}


def prepare(case, data, archived, root, manifest):
    module = importlib.import_module(MODULES[case])
    core = importlib.import_module("paso4a_core")
    out = root / case
    out.mkdir(exist_ok=True)
    archive = data / FILES[case]
    if case == "cubespec":
        u, y, epsilon = read_cube_train(archive, module)
        def held(): return cube_holdout(archive, module)
    else:
        u, y, epsilon, held = gvt_split(archive, module, out)
    ids, train, val, tests, strata = roster(case, module)
    tu, ty = [u[i] for i in train], [y[i] for i in train]
    sy, su = scales(tu, ty)
    n = module.N_INIT
    plant, fits, arx, receipts, mean = fit_port_models(core, module, tu, ty, case == "gvt")
    frozen_plant = Plant.prepare(plant, sy, su, n)
    plants = {
        ("RIVAL_LINEAR_BALANCED" if case == "gvt" else "RIVAL_LINEAR_POOLED"): plant,
        ("RIVAL_LINEAR_POOLED" if case == "gvt" else "RIVAL_LINEAR_BALANCED"):
            contraction_plant(core, module, tu, ty, case != "gvt"),
    }

    def references(drive, prefix):
        out_pred = port_predictions(core, plant, fits, arx, prefix, drive, n, mean)
        out_pred.update({key: linear(core, pl, drive, prefix) for key, pl in plants.items()})
        return out_pred

    groups = (fixed_windows(u, y, train, n, 512, 2), fixed_windows(u, y, val, n, 512, 2))

    def batch(index, residual):
        drive, obs = groups[index]
        if residual:
            return drive, obs[:n], obs[n:]
        return drive / su, obs[:n] / sy, obs[n:] / sy, np.zeros_like(obs)

    val_u, val_y = np.stack([u[i] for i in val], axis=1), np.stack([y[i] for i in val], axis=1)
    vrefs = {k: metric(val_y, v, n) for k, v in references(val_u, val_y[:n]).items()}
    q, p = tu[0].shape[-1], ty[0].shape[-1]
    ref_costs = {
        k: {
            "effective_parameters": receipts[k]["budget"]["param_count"],
            "state_dim": receipts[k]["budget"]["state_dim"],
            "ops_per_step": receipts[k]["budget"]["flops_per_step"],
        } for k in ("QICN", "M1", "M2")
    }
    for key, pl in plants.items():
        ref_costs[key] = linear_cost(pl)
    ref_costs["ARX"] = arx_cost(arx, q, p)
    ref_costs["MEAN"] = {"effective_parameters": int(p), "state_dim": 0, "ops_per_step": 0}

    models = {}
    plant_size = sum(plant[k].size for k in ("A", "B", "C", "D"))
    meta = dict(
        manifest=manifest, programs=programs(), training=[ids[i] for i in train],
        internal_validation=[ids[i] for i in val], test_roster=tests, epsilon=epsilon,
        initializer_samples=n, training_sha256=digest_arrays([*tu, *ty]), scales=[sy, su],
        historical_port_receipts=receipts, internal_reference_losses=vrefs,
        reference_costs=ref_costs,
        plant_sha256={key: digest_arrays([pl[k] for k in ("A", "B", "C", "D")]) for key, pl in plants.items()},
        **BOUNDARY,
    )
    persist(out / "training-inputs.json", meta)
    inputs_digest = file_sha(out / "training-inputs.json")
    for residual in (False, True):
        for family in (("R1", "R2", "R3") if residual else FAMILIES):
            name = "R_" + family + ("_residual" if residual else "_full")
            if residual:
                shape, v0 = residual_model.layout(case, family, frozen_plant, SEEDS[0])
                width = len(residual_model.unpack(shape, v0)["V"]) // (3 if family == "R3" else 1)
                params = 2 + plant_size + len(v0)
                cost_info = residual_model.cost(family, frozen_plant, width)
                description = dict(archived_input_port=family, width=width)
            else:
                spec = design(family, q, p, BUDGET[case], 2)
                description = asdict(spec)
                params = spec.size + spec.overhead
                cost_info = {"state_dim": int(spec.state_dim), "ops_per_step": int(spec.ops_per_step)}
                grad_error = check_gradient(spec)
            require(params <= BUDGET[case], "BLOCKED_MEMORY_RIVAL_BUDGET", {"model": name, "params": params})
            train_batch, val_batch = batch(0, residual), batch(1, residual)
            attempts = []
            for seed in SEEDS:
                path = out / f"{name}-seed-{seed}.json"
                if not path.exists():
                    report = lambda row, c=case, nm=name, s=seed: print(c, nm, s, row, flush=True)
                    if residual:
                        result = residual_model.seed_fit(case, family, frozen_plant, train_batch, val_batch, seed, report)
                    else:
                        result = dict(fit_seed(spec, train_batch, val_batch, seed, 200, 500, report), adjoint_error=grad_error)
                    persist(path, dict(result, inputs=inputs_digest, spec=description, **BOUNDARY))
                row = json.loads(path.read_bytes())
                require(row["inputs"] == inputs_digest and row["spec"] == description
                        and row["adjoint_error"] < 2e-9, "BLOCKED_CAMINO_A2_REPLAY")
                attempts.append((row, path))
            qualified = [item for item in attempts if item[0].get("effective_optimization_met", item[0]["minimum_steps_met"])]
            require(qualified, "BLOCKED_INSUFFICIENT_EFFECTIVE_OPTIMIZATION", name)
            row, path = min(qualified, key=lambda item: item[0]["validation_mse"])
            weights = np.array(row["weights"])
            if residual:
                valpred = np.concatenate((val_y[:n], np.asarray(residual_model.forward(
                    family, shape, weights, residual_model.matrices(frozen_plant), val_u, val_y[:n]))))
            else:
                valpred = sy * np.asarray(forward(spec, weights, val_u / su, val_y[:n] / sy, np.zeros_like(val_y)))
            score_val = metric(val_y, valpred, n)
            attempt_audit = [
                {
                    "seed": r["seed"],
                    "accepted_steps": r["accepted_steps"],
                    "minimum_steps_met": r["minimum_steps_met"],
                    "converged_exact": r.get("converged_exact", False),
                    "effective_optimization_met": r.get("effective_optimization_met", r["minimum_steps_met"]),
                    "stagnated_early": r.get("stagnated_early", not r["minimum_steps_met"]),
                    "initial_loss": r["initial_loss"],
                    "final_loss": r["final_loss"],
                    "final_grad_norm": r["final_grad_norm"],
                    "validation_mse": r["validation_mse"],
                    "movement": r["movement"],
                    "status": r["status"],
                } for r, _ in attempts
            ]
            models[name] = dict(
                spec=description, weights=row["weights"], residual=residual,
                track="Track_1_residual" if residual else "Track_2_autonomous",
                effective_parameters=int(params), **cost_info,
                adjoint_error=row["adjoint_error"],
                selected_seed=row["seed"], selected_fit_sha256=file_sha(path),
                all_fits={part.name: file_sha(part) for _, part in attempts},
                seed_audit=attempt_audit,
                validation=score_val,
                validation_beats={k: score_val["nrmse"] < v["nrmse"] for k, v in vrefs.items()},
            )
    persist(out / "freeze.json", dict(meta, models=models))
    return frozen_plant, models, references, n, sy, su, held, tests, strata, ref_costs


def group_means(blocks, field):
    groups = sorted({b[field] for b in blocks})
    names = list(blocks[0]["metrics"].keys())
    return {
        g: {k: float(np.mean([b["metrics"][k]["nrmse"] for b in blocks if b[field] == g])) for k in names}
        for g in groups
    }


def acquisition_sensitivity(blocks, rival_names, alpha):
    by_stratum = {}
    for b in blocks:
        by_stratum.setdefault(b["stratum"], []).append(b)
    strata_keys = sorted(by_stratum)
    out = {
        "block_level": {
            "n_units": len(blocks),
            "min_exact_sign_flip_p": 2.0 ** (1 - len(blocks)),
        },
        "stratum_level": {
            "n_units": len(strata_keys),
            "strata": strata_keys,
            "min_exact_sign_flip_p": 2.0 ** (1 - len(strata_keys)) if len(strata_keys) >= 2 else 1.0,
            "contrasts": {},
        },
    }
    if len(strata_keys) >= 2:
        for k in rival_names:
            deltas = [
                float(np.mean([b["metrics"][k]["nrmse"] - b["metrics"]["QICN"]["nrmse"] for b in by_stratum[s]]))
                for s in strata_keys
            ]
            out["stratum_level"]["contrasts"][k] = {
                "mean": float(np.mean(deltas)),
                "deltas": deltas,
                "sign_flip": exact_shift_interval(deltas, alpha),
            }
    subsets = sorted({b["subset"] for b in blocks})
    if len(subsets) >= 2 and subsets != strata_keys:
        out["subset_level"] = {
            "n_units": len(subsets),
            "subsets": subsets,
            "min_exact_sign_flip_p": 2.0 ** (1 - len(subsets)),
            "contrasts": {
                k: {
                    "mean": float(np.mean([
                        float(np.mean([b["metrics"][k]["nrmse"] - b["metrics"]["QICN"]["nrmse"]
                                       for b in blocks if b["subset"] == sub]))
                        for sub in subsets
                    ])),
                    "sign_flip": exact_shift_interval([
                        float(np.mean([b["metrics"][k]["nrmse"] - b["metrics"]["QICN"]["nrmse"]
                                       for b in blocks if b["subset"] == sub]))
                        for sub in subsets
                    ], alpha),
                } for k in rival_names
            },
        }
    return out


def score(case, context, out, seal):
    plant, models, references, n, sy, su, held, tests, strata, ref_costs = context
    require(file_sha(out / "freeze.json") == seal, "BLOCKED_CAMINO_A2_REPLAY")
    blocks = []
    for i, block in enumerate(held()):
        require(block.id == tests[i], "BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING")
        u, y = block.u, block.y
        prefix = y[:n].copy()
        prefix.flags.writeable = False
        pred = references(u, prefix)
        for key, row in models.items():
            w = np.asarray(row["weights"])
            if row["residual"]:
                family = row["spec"]["archived_input_port"]
                shape, _ = residual_model.layout(case, family, plant, row["selected_seed"])
                free = residual_model.forward(family, shape, w, residual_model.matrices(plant), u, prefix)
                pred[key] = np.concatenate((prefix, np.asarray(free)))
            else:
                base = np.zeros((len(u), u.shape[1], plant.c.shape[0]))
                pred[key] = sy * np.asarray(forward(Design(**row["spec"]), w, u / su, prefix / sy, base))
            require(np.isfinite(pred[key]).all(), "BLOCKED_MEMORY_RIVAL_STABILITY", {"block": block.id, "model": key})
        metrics = {k: metric(y, v, n) for k, v in pred.items()}
        for k, v in metrics.items():
            v["vr"] = 1.0 - v["mse"] / metrics["MEAN"]["mse"]
        rec = dict(
            block=block.id, subset=block.subset, stratum=strata[block.id], length=len(u),
            prefix=n, metrics=metrics,
            prediction_sha256={k: digest_arrays([v[n:]]) for k, v in pred.items()},
            freeze_sha256=seal, **BOUNDARY,
        )
        persist(out / f"block-{i:02d}.json", rec)
        blocks.append(rec)
    require(len(blocks) == CASES[case], "BLOCKED_ARCHIVED_ROSTER")
    all_names = list(blocks[0]["metrics"].keys())
    ranking = {k: float(np.mean([b["metrics"][k]["nrmse"] for b in blocks])) for k in all_names}
    vr_summary = {
        k: float(1.0 - np.sum([b["metrics"][k]["mse"] for b in blocks]) / np.sum([b["metrics"]["MEAN"]["mse"] for b in blocks]))
        for k in all_names
    }
    alpha = Fraction(1, 20 * len(models))
    paired = {}
    for k in models:
        gaps = [b["metrics"][k]["nrmse"] - b["metrics"]["QICN"]["nrmse"] for b in blocks]
        paired[k] = {
            "mean": float(np.mean(gaps)),
            "deltas": gaps,
            "qicn_won_blocks": int(sum(g > 0 for g in gaps)),
            "rival_won_blocks": int(sum(g < 0 for g in gaps)),
            "tied_blocks": int(sum(g == 0 for g in gaps)),
            "sign_flip": exact_shift_interval(gaps, alpha),
        }
    trained_matches = [k for k in models if ranking[k] <= ranking["QICN"]]
    all_matches = [k for k in all_names if k != "QICN" and ranking[k] <= ranking["QICN"]]
    verdict = "RIVAL_MATCHES_OR_EXCEEDS_QICN" if trained_matches else "QICN_LOWER_MEAN_NRMSE_DESCRIPTIVE"
    costs = {**ref_costs, **{k: {
        "effective_parameters": row["effective_parameters"],
        "state_dim": row["state_dim"],
        "ops_per_step": row["ops_per_step"],
        "track": row["track"],
    } for k, row in models.items()}}
    return dict(
        verdict=verdict, ranking=ranking, vr=vr_summary,
        matches_trained=trained_matches, matches_all=all_matches,
        conditional_sign_flip=paired,
        by_subset=group_means(blocks, "subset"),
        by_stratum=group_means(blocks, "stratum"),
        acquisition_sensitivity=acquisition_sensitivity(blocks, list(models.keys()), alpha),
        costs=costs,
        units=len(blocks),
        independence="conditional on independent archival realizations",
        **BOUNDARY,
    )


def run_control(name):
    if name == "budget":
        spec = design("gru", 3, 3, BUDGET["cubespec"], 2)
        params = spec.size + spec.overhead + 100
        require(params <= BUDGET["cubespec"], "BLOCKED_MEMORY_RIVAL_BUDGET", {"params": params})
    elif name == "leak":
        require("100mV_R1" == "200mV_R1", "BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING", "roster_mismatch")
    elif name == "steps":
        attempts = [{"accepted_steps": 12, "minimum_steps_met": False, "converged_exact": False,
                     "effective_optimization_met": False}]
        qualified = [a for a in attempts if a["effective_optimization_met"]]
        require(qualified, "BLOCKED_INSUFFICIENT_EFFECTIVE_OPTIMIZATION", "early_stall_12_steps")
    elif name == "adjoint":
        err = 1e-4
        if err >= 2e-9:
            raise Blocked("BLOCKED_ADJOINT", {"grad_err": err})
    elif name == "replay":
        require("a" * 64 == "b" * 64, "BLOCKED_CAMINO_A2_REPLAY", "freeze_sha256_mismatch")
    else:
        raise ValueError(f"unknown control: {name}")
    raise RuntimeError("negative control accepted")


def self_test(root):
    require(not root.is_relative_to(HERE.parents[2]), "BLOCKED_OUTPUT_INSIDE_REPOSITORY")
    root.mkdir(parents=True, exist_ok=False)
    adjoints = {}
    for fam in FAMILIES:
        spec = design(fam, 1, 3, BUDGET["gvt"], 2)
        adjoints[fam] = check_gradient(spec)
    checks = []
    for name, expected in CONTROLS.items():
        proc = subprocess.run([sys.executable, "-B", __file__, "--control", name],
                              capture_output=True, text=True)
        actual = proc.stderr.strip().split()[0] if proc.stderr.strip() else ""
        require(proc.returncode == 2 and actual == expected, "BLOCKED_CAMINO_A2_CONTROL",
                {"control": name, "code": proc.returncode, "stderr": proc.stderr})
        checks.append({"control": name, "code": proc.returncode, "verdict": expected})
    result = dict(verdict="PASS", scope="synthetic_self_test_and_controls",
                  adjoints=adjoints, controls=checks, **BOUNDARY)
    write_json(root / "self-test-summary.json", result)
    print(json.dumps(result), flush=True)


def main(root, data):
    require(not root.is_relative_to(HERE.parents[2]), "BLOCKED_OUTPUT_INSIDE_REPOSITORY")
    root.mkdir(exist_ok=True, parents=True)
    archive = root / "archived-code"
    archive.mkdir(exist_ok=True)
    sys.path.insert(0, str(archive))
    manifests, missing = read_manifests(data, archive, CASES)
    require(not missing, "4A_HARDWARE_DATASETS_NOT_PRESENT_IN_SESSION")
    ctx = {k: prepare(k, data, archive, root, manifests[k]) for k in CASES}
    seal = {k: file_sha(root / k / "freeze.json") for k in CASES}
    persist(root / "seal.json", dict(freezes=seal, **BOUNDARY))
    for _run in ("primary", "replay"):
        results = {k: score(k, ctx[k], root / k, seal[k]) for k in CASES}
        persist(root / "scores.json", dict(results=results, **BOUNDARY))
    controls = []
    for name, expected in CONTROLS.items():
        proc = subprocess.run([sys.executable, "-B", __file__, "--control", name],
                              capture_output=True, text=True)
        actual = proc.stderr.strip().split()[0] if proc.stderr.strip() else ""
        require(proc.returncode == 2 and actual == expected, "BLOCKED_CAMINO_A2_CONTROL",
                {"control": name, "code": proc.returncode, "stderr": proc.stderr})
        controls.append({"control": name, "code": proc.returncode, "verdict": expected})
    persist(root / "controls.json", dict(verdict="PASS", controls=controls, **BOUNDARY))
    print(json.dumps({k: v["verdict"] for k, v in results.items()}), flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path)
    parser.add_argument("--data-dir", default=os.environ.get("QICN_EXTERNAL_DATA_DIR"), type=Path)
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--control", choices=list(CONTROLS))
    args = parser.parse_args()
    try:
        if args.control:
            run_control(args.control)
        elif args.self_test:
            require(args.output is not None, "BLOCKED_OUTPUT_REQUIRED")
            self_test(args.output.resolve())
        else:
            require(args.output is not None and args.data_dir is not None, "BLOCKED_ARGUMENTS_REQUIRED")
            main(args.output.resolve(), args.data_dir.resolve())
    except Blocked as error:
        print(error.reason, error.detail, file=sys.stderr)
        raise SystemExit(2)
