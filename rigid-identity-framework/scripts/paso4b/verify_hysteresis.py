"""Subfase C (Camino 1B): equal-budget free-rollout comparison on EMPS, Silverbox, and Bouc-Wen.

Real physical hardware benchmarks (EMPS, Silverbox) are strictly separated from
the third-party simulator (Bouc-Wen). All models are sealed before held() is accessed.
"""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
os.environ["OPENBLAS_NUM_THREADS"] = "1"
import numpy as np

from campaign_hysteresis_data import FILES, N as PREFIX_LEN, digest, load as load_benchmark
from campaign_hysteresis_models import (
    NORM_OVERHEAD, OPS_BUDGET, TRAINABLE_BUDGET, StopPlantSpec,
    check_all_gradients, describe_spec, fit_recurrent_hysteresis_seed, fit_siso_arx, fit_stop_plant_seed,
    make_specs, predict_model, rollout_siso_arx,
)
from campaign_recurrent import FLAGS, SEEDS
from retrospective_models import digest_arrays
from run_retrospective_memory_rival_4a import file_sha, write_json
from trained_closed_loop_rivals import Blocked, require

HERE = Path(__file__).resolve().parent
PROTAGONISTS = ("QICN_stop", "R_gru", "R_leaky", "R_narx")
HARDWARE_CASES = ("EMPS", "Silverbox")
SIMULATOR_CASES = ("BoucWen",)
ALL_CASES = (*HARDWARE_CASES, *SIMULATOR_CASES)
EVIDENCE_LABELS = {
    "EMPS": "retrospective_external_benchmark_uncertified",
    "Silverbox": "retrospective_external_benchmark_uncertified",
    "BoucWen": "third_party_simulator_uncertified",
}
UNITS = {
    "EMPS": {"input": "vir (V motor force command)", "output": "qm (m prismatic position)"},
    "Silverbox": {"input": "V1 (V)", "output": "V2 (V)"},
    "BoucWen": {"input": "u (N simulated excitation)", "output": "y (m simulated displacement)"},
}
CONTROLS = {
    "budget": "BLOCKED_HYSTERESIS_BUDGET",
    "ops": "BLOCKED_HYSTERESIS_OPS_BUDGET",
    "sha256": "BLOCKED_EXTERNAL_DATA_SHA256",
    "label": "BLOCKED_SIMULATOR_MIXED_WITH_HARDWARE",
    "replay": "BLOCKED_HYSTERESIS_REPLAY",
}


def boundary(case):
    return dict(evidence_label=EVIDENCE_LABELS[case], **FLAGS)


def persist(path, value):
    if path.exists():
        require(json.loads(path.read_bytes()) == value, "BLOCKED_HYSTERESIS_REPLAY", path.name)
    else:
        write_json(path, value)


def programs():
    files = ("campaign_hysteresis_data.py", "campaign_hysteresis_models.py",
             "campaign_recurrent.py", Path(__file__).name)
    return {s: file_sha(HERE / s) for s in files}


def make_train_windows(u_norm, y_norm, prefix_len=PREFIX_LEN):
    # Adapt free-rollout window length strictly from training signal zero-crossings
    # so slow physical strokes (e.g. EMPS ~5800-sample cycle) include full reversals.
    yc = y_norm[:, 0] - float(np.mean(y_norm[:, 0]))
    zc = int(np.sum(np.diff(np.signbit(yc))))
    est_cycle = 2.0 * len(yc) / max(1, zc)
    if est_cycle > 512.0:
        horizon, count = 2048, 6
    elif len(u_norm) >= 16384:
        horizon, count = 512, 16
    else:
        horizon, count = 512, 8
    avail = len(u_norm) - prefix_len - horizon
    require(avail >= 0, "BLOCKED_HYSTERESIS_WINDOW")
    starts = np.linspace(0, avail, count, dtype=int)
    us = np.stack([u_norm[s:s + prefix_len + horizon] for s in starts], axis=1)
    ys = np.stack([y_norm[s:s + prefix_len + horizon] for s in starts], axis=1)
    return us, ys[:prefix_len], ys[prefix_len:], {"horizon": horizon, "count": count, "est_train_cycle": float(est_cycle)}


def eval_metrics(y_true, y_pred, sd_y_train, prefix_len=PREFIX_LEN):
    obs = y_true[prefix_len:]
    est = y_pred[prefix_len:]
    require(np.isfinite(est).all() and obs.shape == est.shape, "BLOCKED_HYSTERESIS_ROLLOUT")
    mse = float(np.mean((obs - est) ** 2))
    rmse = float(np.sqrt(mse))
    var_obs = float(np.var(obs))
    var_est = float(np.var(est))
    require(var_obs > 0 and sd_y_train > 0, "BLOCKED_HYSTERESIS_SCALE")
    return {
        "nrmse": float(rmse / sd_y_train),
        "rmse": rmse,
        "mse": mse,
        "vr": float(1.0 - mse / var_obs),
        "prediction_variance_ratio": float(var_est / var_obs),
        "observed_std": float(np.sqrt(var_obs)),
        "train_y_std": float(sd_y_train),
        "scored_samples": int(len(obs)),
    }


def prepare(case, data_dir, root, specs, grad_errors):
    out = root / case
    out.mkdir(exist_ok=True)
    train, val, split_ids, held = load_benchmark(case, data_dir)
    u_tr, y_tr = train
    u_va, y_va = val
    mu_u, sd_u = float(np.mean(u_tr)), float(np.std(u_tr))
    mu_y, sd_y = float(np.mean(y_tr)), float(np.std(y_tr))
    require(sd_u > 0 and sd_y > 0, "BLOCKED_HYSTERESIS_SCALE")

    u_tr_n = (u_tr - mu_u) / sd_u
    y_tr_n = (y_tr - mu_y) / sd_y
    u_va_n = (u_va - mu_u) / sd_u
    y_va_n = (y_va - mu_y) / sd_y

    # Training windows adapted strictly from train signal period + full-length validation rollout.
    tr_u, tr_pre, tr_tgt, win_info = make_train_windows(u_tr_n, y_tr_n, PREFIX_LEN)
    va_u_3d = u_va_n[:, None, :]
    va_pre_3d = y_va_n[:PREFIX_LEN, None, :]
    va_tgt_3d = y_va_n[PREFIX_LEN:, None, :]

    # Baselines: MEAN and free-run ARX(8, 8).
    arx_fit = fit_siso_arx(u_tr_n, y_tr_n, u_va_n, y_va_n, na=8, nb=8, prefix_len=PREFIX_LEN)
    arx_val_pred = mu_y + sd_y * rollout_siso_arx(arx_fit["weights"], u_va_n, y_va_n[:PREFIX_LEN], arx_fit["na"], arx_fit["nb"])
    mean_val_pred = np.full_like(y_va, mu_y)
    baseline_val = {
        "MEAN": eval_metrics(y_va, mean_val_pred, sd_y),
        "ARX": eval_metrics(y_va, arx_val_pred, sd_y),
    }
    baseline_costs = {
        "MEAN": {"trainable_parameters": 1, "normalization_scalars": NORM_OVERHEAD, "state_dim": 0, "ops_per_step": 0, "tier": "baseline"},
        "ARX": {"trainable_parameters": int(len(arx_fit["weights"])), "normalization_scalars": NORM_OVERHEAD,
                "state_dim": int(arx_fit["na"] + arx_fit["nb"] + 1),
                "ops_per_step": int(2 * len(arx_fit["weights"])), "tier": "baseline"},
    }

    archive_name, archive_sha = FILES[case]
    meta = dict(
        case=case,
        kind="third_party_simulator" if case in SIMULATOR_CASES else "physical_hardware",
        archive=archive_name,
        archive_sha256=archive_sha,
        units=UNITS[case],
        split_ids=split_ids,
        prefix_samples=PREFIX_LEN,
        train_samples=int(len(u_tr)),
        val_samples=int(len(u_va)),
        train_windows=win_info,
        normalization={"mu_u": mu_u, "sd_u": sd_u, "mu_y": mu_y, "sd_y": sd_y},
        training_sha256=digest_arrays([u_tr, y_tr]),
        validation_sha256=digest_arrays([u_va, y_va]),
        arx=arx_fit,
        baseline_validation=baseline_val,
        baseline_costs=baseline_costs,
        programs=programs(),
        **boundary(case),
    )
    persist(out / "training-inputs.json", meta)
    inputs_sha = file_sha(out / "training-inputs.json")

    models = {}
    for name, spec in specs.items():
        desc = describe_spec(name, spec)
        if name in PROTAGONISTS:
            require(desc["trainable_parameters"] <= TRAINABLE_BUDGET, "BLOCKED_HYSTERESIS_BUDGET", desc)
            require(desc["ops_per_step"] <= OPS_BUDGET, "BLOCKED_HYSTERESIS_OPS_BUDGET", desc)
        attempts = []
        for seed in SEEDS:
            path = out / f"{name}-seed-{seed}.json"
            if not path.exists():
                report = lambda row, c=case, nm=name, s=seed: print(c, nm, s, row, flush=True)
                if isinstance(spec, StopPlantSpec):
                    res = fit_stop_plant_seed(spec, (tr_u, tr_pre, tr_tgt), (va_u_3d, va_pre_3d, va_tgt_3d),
                                              seed, progress=report)
                else:
                    tr_b = (tr_u, tr_pre, tr_tgt, np.zeros_like(tr_u))
                    va_b = (va_u_3d, va_pre_3d, va_tgt_3d, np.zeros_like(va_u_3d))
                    res = fit_recurrent_hysteresis_seed(spec, tr_b, va_b, seed, progress=report)
                persist(path, dict(res, inputs=inputs_sha, spec=desc["spec"],
                                   adjoint_error=grad_errors[name], **boundary(case)))
            row = json.loads(path.read_bytes())
            require(row["inputs"] == inputs_sha and row["spec"] == desc["spec"]
                    and row["adjoint_error"] < 2e-9, "BLOCKED_HYSTERESIS_REPLAY")
            attempts.append((row, path))
        qualified = [item for item in attempts if item[0].get("effective_optimization_met", item[0]["minimum_steps_met"])]
        if not qualified:
            # Record stagnation honestly and still fall back only if finite? No: strict gate!
            require(qualified, "BLOCKED_INSUFFICIENT_EFFECTIVE_OPTIMIZATION", {"case": case, "model": name})
        row, path = min(qualified, key=lambda item: item[0]["validation_mse"])
        val_pred_n = predict_model(name, spec, row["weights"], va_u_3d, va_pre_3d)[:, 0, :]
        val_metrics = eval_metrics(y_va, mu_y + sd_y * val_pred_n, sd_y)
        seed_audit = [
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
            **desc,
            tier="protagonist" if name in PROTAGONISTS else "baseline",
            weights=row["weights"],
            weights_sha256=digest_arrays([np.asarray(row["weights"], dtype=np.float64)]),
            adjoint_error=row["adjoint_error"],
            selected_seed=row["seed"],
            selected_fit_sha256=file_sha(path),
            all_fits={p.name: file_sha(p) for _, p in attempts},
            seed_audit=seed_audit,
            stability_certificate=row.get("stability_certificate"),
            validation=val_metrics,
        )
    persist(out / "freeze.json", dict(meta, models=models))
    return meta, models, held, specs


def score(case, context, out, seal):
    meta, models, held, specs = context
    require(file_sha(out / "freeze.json") == seal, "BLOCKED_HYSTERESIS_REPLAY")
    norm = meta["normalization"]
    mu_u, sd_u, mu_y, sd_y = norm["mu_u"], norm["sd_u"], norm["mu_y"], norm["sd_y"]
    arx = meta["arx"]
    records = []
    for idx, (rec_id, is_primary, (u_te, y_te)) in enumerate(held()):
        u_te_n = (u_te - mu_u) / sd_u
        y_te_n = (y_te - mu_y) / sd_y
        u_3d = u_te_n[:, None, :]
        pre_3d = y_te_n[:PREFIX_LEN, None, :].copy()
        pre_3d.flags.writeable = False

        preds = {
            "MEAN": np.full_like(y_te, mu_y),
            "ARX": mu_y + sd_y * rollout_siso_arx(arx["weights"], u_te_n, y_te_n[:PREFIX_LEN], arx["na"], arx["nb"]),
        }
        for name, row in models.items():
            pred_n = predict_model(name, specs[name], row["weights"], u_3d, pre_3d)[:, 0, :]
            preds[name] = mu_y + sd_y * pred_n

        metrics = {k: eval_metrics(y_te, v, sd_y) for k, v in preds.items()}
        protag_ranking = {k: metrics[k]["nrmse"] for k in PROTAGONISTS}
        matches = [k for k in PROTAGONISTS if k != "QICN_stop" and protag_ranking[k] <= protag_ranking["QICN_stop"]]
        best_protag = min(protag_ranking, key=protag_ranking.get)
        best_overall = min(metrics, key=lambda k: metrics[k]["nrmse"])
        rec = dict(
            record_id=rec_id,
            is_primary=bool(is_primary),
            shares_acquisition_with_train=bool(case == "Silverbox" and not is_primary),
            total_samples=int(len(u_te)),
            prefix_samples=PREFIX_LEN,
            test_sha256=digest_arrays([u_te, y_te]),
            metrics=metrics,
            protagonist_ranking=protag_ranking,
            best_protagonist=best_protag,
            best_overall=best_overall,
            rivals_matching_or_exceeding_qicn=matches,
            verdict="RIVAL_MATCHES_OR_EXCEEDS_QICN" if matches else "QICN_LOWER_NRMSE_DESCRIPTIVE_SINGLE_ACQUISITION",
            n_independent_acquisitions=1,
            bilateral_sign_flip_p=1.0,
            inferential_status="DESCRIPTIVE_ONLY_SINGLE_ACQUISITION",
            prediction_sha256={k: digest_arrays([v[PREFIX_LEN:]]) for k, v in preds.items()},
            freeze_sha256=seal,
            **boundary(case),
        )
        persist(out / f"scored-{idx:02d}.json", rec)
        records.append(rec)

    costs = {**meta["baseline_costs"], **{
        k: {
            "trainable_parameters": row["trainable_parameters"],
            "normalization_scalars": row["normalization_scalars"],
            "state_dim": row["state_dim"],
            "ops_per_step": row["ops_per_step"],
            "tier": row["tier"],
        } for k, row in models.items()
    }}
    return dict(
        case=case,
        kind=meta["kind"],
        archive=meta["archive"],
        archive_sha256=meta["archive_sha256"],
        freeze_sha256=seal,
        costs=costs,
        records=records,
        **boundary(case),
    )


def run_control(name):
    if name == "budget":
        spec = StopPlantSpec("QICN_stop", blocks=3, stops=60, taps=4)
        require(spec.size <= TRAINABLE_BUDGET, "BLOCKED_HYSTERESIS_BUDGET", {"size": spec.size})
    elif name == "ops":
        ops = OPS_BUDGET + 1
        require(ops <= OPS_BUDGET, "BLOCKED_HYSTERESIS_OPS_BUDGET", {"ops": ops})
    elif name == "sha256":
        require("0" * 64 == FILES["EMPS"][1], "BLOCKED_EXTERNAL_DATA_SHA256", "altered_archive_digest")
    elif name == "label":
        hardware_table = ["EMPS", "Silverbox", "BoucWen"]
        require(all(EVIDENCE_LABELS[c] == "retrospective_external_benchmark_uncertified" for c in hardware_table),
                "BLOCKED_SIMULATOR_MIXED_WITH_HARDWARE", "BoucWen_is_third_party_simulator_uncertified")
    elif name == "replay":
        require("a" * 64 == "b" * 64, "BLOCKED_HYSTERESIS_REPLAY", "freeze_sha256_mismatch")
    else:
        raise ValueError(f"unknown control: {name}")
    raise RuntimeError("negative control accepted")


def run_controls():
    checks = []
    for name, expected in CONTROLS.items():
        proc = subprocess.run([sys.executable, "-B", __file__, "--control", name],
                              capture_output=True, text=True)
        actual = proc.stderr.strip().split()[0] if proc.stderr.strip() else ""
        require(proc.returncode == 2 and actual == expected, "BLOCKED_HYSTERESIS_CONTROL",
                {"control": name, "code": proc.returncode, "stderr": proc.stderr})
        checks.append({"control": name, "code": proc.returncode, "verdict": expected})
    return checks


def self_test(root):
    require(not root.is_relative_to(HERE.parents[2]), "BLOCKED_OUTPUT_INSIDE_REPOSITORY")
    root.mkdir(parents=True, exist_ok=False)
    specs = make_specs()
    adjoints = check_all_gradients(specs)
    budgets = {k: describe_spec(k, sp) for k, sp in specs.items()}
    controls = run_controls()
    result = dict(
        verdict="PASS", scope="synthetic_self_test_and_controls",
        adjoints=adjoints, budgets=budgets, controls=controls,
        evidence_label="synthetic_shape_fixture", **FLAGS,
    )
    write_json(root / "self-test-summary.json", result)
    print(json.dumps(result), flush=True)


def main(root, data_dir):
    require(not root.is_relative_to(HERE.parents[2]), "BLOCKED_OUTPUT_INSIDE_REPOSITORY")
    root.mkdir(exist_ok=True, parents=True)
    specs = make_specs()
    adjoints = check_all_gradients(specs)
    persist(root / "adjoints.json", dict(adjoints=adjoints, **FLAGS))
    ctx = {c: prepare(c, data_dir, root, specs, adjoints) for c in ALL_CASES}
    seal = {c: file_sha(root / c / "freeze.json") for c in ALL_CASES}
    persist(root / "seal.json", dict(freezes=seal, **FLAGS))
    for _pass in ("primary", "replay"):
        scored = {c: score(c, ctx[c], root / c, seal[c]) for c in ALL_CASES}
        hardware_table = {c: scored[c] for c in HARDWARE_CASES}
        simulator_table = {c: scored[c] for c in SIMULATOR_CASES}
        require(set(hardware_table).isdisjoint(simulator_table), "BLOCKED_SIMULATOR_MIXED_WITH_HARDWARE")
        summary = dict(
            verdict="HYSTERESIS_BENCHMARK_COMPARISON_COMPLETE",
            physical_hardware_benchmarks=hardware_table,
            third_party_simulator_benchmarks=simulator_table,
            adjoints=adjoints,
            **FLAGS,
        )
        persist(root / "scores.json", summary)
    controls = run_controls()
    persist(root / "controls.json", dict(verdict="PASS", controls=controls, **FLAGS))
    print(json.dumps({
        "hardware": {c: scored[c]["records"][0]["verdict"] for c in HARDWARE_CASES},
        "simulator": {c: scored[c]["records"][0]["verdict"] for c in SIMULATOR_CASES},
        "controls": len(controls),
    }), flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path)
    parser.add_argument("--data-dir", default=os.environ.get("QICN_HYSTERESIS_DATA_DIR"), type=Path)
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
