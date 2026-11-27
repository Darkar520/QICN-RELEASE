#!/usr/bin/env python3
"""Paso 4A-1 External Empirical Campaign Runner: CubeSpec Fine Steering Mirror (FSM).

Strictly enforces Etapa 0 freeze manifest SHA-256 verification before accessing any
*_test tensor. Evaluates QICN_BIDIR_LURE against fair coupled-linear, ARX,
equal-architecture factorized bipartitions, equal replica, and null rivals,
then invokes the repository's Node inference bridge (operational-measurements.js
and independent-block-inference.js).

Portable: contains zero machine-specific paths.
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import time
from pathlib import Path
from typing import Any, Sequence

import numpy as np

SCRIPT_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(SCRIPT_DIR))

from paso4a_core import (  # noqa: E402
    compute_lyapunov_contraction,
    estimate_bla_frf,
    exact_paired_sign_flip,
    fd_subspace_realize,
    fit_arx_mimo,
    fit_qicn_lure_feedback,
    fit_x0_batch,
    rollout_arx_mimo,
    rollout_qicn_lure_closed_loop,
    sha256_file,
    sim_ss_batch,
    verify_freeze_manifest,
)

LEVELS = ("100mV", "200mV", "300mV")
N_SAMPLES = 8192
N_INIT = 100
EXC_BINS = np.arange(1, 3840)
FREQS_RAD = 2.0 * np.pi * EXC_BINS / N_SAMPLES

# Frozen Etapa 0 hyperparameters (calibrated strictly on train R=0..2 -> R=3..5)
FROZEN_CONFIG = {
    "q_subspace": 50,
    "nx_total": 36,
    "nx_per_channel_factorized": 12,
    "lure_radii_y": [0.15, 0.45, 1.0, 2.0],
    "lure_gamma_env": 0.02,
    "lure_env_clip": 9.0,
    "lure_lam_rel": 0.003,
    "arx_na": 24,
    "arx_nb": 24,
    "arx_lam_rel": 1e-4,
    "alpha_family": 0.05,
    "alpha_splits": {
        "H1_I_int_vs_best_bipartition": 0.02,
        "H2a_nonlinear_vs_linear_pooled": 0.015,
        "H2b_nonlinear_vs_linear_balanced": 0.015,
    },
    "bipartitions": {
        "FACTORIZED_BIPARTITION_0": [[0], [1, 2]],
        "FACTORIZED_BIPARTITION_1": [[1], [0, 2]],
        "FACTORIZED_BIPARTITION_2": [[2], [0, 1]],
        "FACTORIZED_DIAGONAL": [[0], [1], [2]],
    },
}


def compute_train_noise_floor(data: Any) -> dict[str, Any]:
    """Estimate empirical instrument noise strictly from *_train P=2 repeatability."""
    per_level = {}
    nrmse_floors = []
    for lv in LEVELS:
        y = data[f"y_{lv}_train"]  # (8192, 3, 6, 2)
        diff = (y[N_INIT:, :, :, 1] - y[N_INIT:, :, :, 0]) / np.sqrt(2.0)
        noise_um = np.sqrt(np.mean(diff**2, axis=(0, 2))) * 1e6  # (3,)
        sig_um = np.std(y[N_INIT:, :, :, :], axis=(0, 2, 3)) * 1e6  # (3,)
        nrmse = noise_um / sig_um
        per_level[lv] = {
            "noise_rms_um_by_channel": [float(v) for v in noise_um],
            "noise_rms_um_mean": float(np.mean(noise_um)),
            "signal_std_um_by_channel": [float(v) for v in sig_um],
            "noise_nrmse_by_channel": [float(v) for v in nrmse],
            "noise_nrmse_mean": float(np.mean(nrmse)),
        }
        nrmse_floors.append(float(np.mean(nrmse)))
    return {
        "source": "train_only_P2_period_repeatability",
        "per_level": per_level,
        "mean_nrmse_floor": float(np.mean(nrmse_floors)),
        "max_level_nrmse_floor": float(np.max(nrmse_floors)),
    }


def fit_partitioned_qicn_lure(
    u_fit_list: Sequence[np.ndarray],
    y_fit_list: Sequence[np.ndarray],
    U_fit: np.ndarray,
    Y_fit: np.ndarray,
    groups: Sequence[Sequence[int]],
) -> list[dict[str, Any]]:
    """Fit independent QICN_BIDIR_LURE subsystems on each partition block (equal total nx)."""
    subsystems = []
    for grp in groups:
        idx = list(grp)
        nx_g = FROZEN_CONFIG["nx_per_channel_factorized"] * len(idx)
        u_g_list = [u[:, idx] for u in u_fit_list]
        y_g_list = [y[:, idx] for y in y_fit_list]
        G_g = estimate_bla_frf(u_g_list, y_g_list, EXC_BINS)
        ss_g = fd_subspace_realize(
            G_g[EXC_BINS], FREQS_RAD, q=FROZEN_CONFIG["q_subspace"], nx=nx_g
        )
        lure_g = fit_qicn_lure_feedback(
            ss_g,
            U_fit[:, :, idx],
            Y_fit[:, :, idx],
            n_init=N_INIT,
            radii_y=FROZEN_CONFIG["lure_radii_y"],
            gamma_env=FROZEN_CONFIG["lure_gamma_env"],
            lam_rel=FROZEN_CONFIG["lure_lam_rel"],
            env_clip=FROZEN_CONFIG["lure_env_clip"],
        )
        subsystems.append({"channels": idx, "ss": ss_g, "lure": lure_g})
    return subsystems


def rollout_partitioned_qicn_lure(
    subsystems: Sequence[dict[str, Any]],
    U_eval: np.ndarray,
    Y_init: np.ndarray,
) -> tuple[np.ndarray, bool]:
    Y_pred = np.zeros((U_eval.shape[0], U_eval.shape[1], Y_init.shape[2]), dtype=np.float64)
    all_stable = True
    for sub in subsystems:
        idx = sub["channels"]
        Yp, stable = rollout_qicn_lure_closed_loop(
            sub["ss"], sub["lure"], U_eval[:, :, idx], Y_init[:, :, idx], n_init=N_INIT
        )
        Y_pred[:, :, idx] = Yp
        all_stable = all_stable and stable
    return Y_pred, all_stable


def score_predictions_by_block(
    Y_true: np.ndarray,
    Y_pred: np.ndarray,
    block_meta: Sequence[dict[str, Any]],
) -> dict[str, Any]:
    """Compute official RMSE (um), NRMSE, and variance_ratio aggregated to independent outer blocks.

    Each independent outer realization b averages its P=2 steady-state periods into
    ONE scalar block score to prevent within-realization pseudoreplication.
    """
    # Y_true, Y_pred: (8192, n_blocks * 2, 3)
    n_blocks = len(block_meta)
    per_block = []
    by_level: dict[str, list[dict[str, Any]]] = {lv: [] for lv in LEVELS}

    for b_idx, meta in enumerate(block_meta):
        p0, p1 = 2 * b_idx, 2 * b_idx + 1
        rmses_p, nrmses_p, mse_p, var_p = [], [], [], []
        for slot in (p0, p1):
            yt = Y_true[N_INIT:, slot, :]
            yp = Y_pred[N_INIT:, slot, :]
            err = yt - yp
            rmse_ch = np.sqrt(np.mean(err**2, axis=0))  # meters (3,)
            std_ch = np.std(yt, axis=0)  # meters (3,)
            rmses_p.append(rmse_ch * 1e6)  # um
            nrmses_p.append(rmse_ch / std_ch)
            mse_p.append(np.mean(err**2))
            var_p.append(np.mean((yt - np.mean(yt, axis=0)) ** 2))
        rmse_ch_mean = np.mean(rmses_p, axis=0)  # (3,)
        nrmse_ch_mean = np.mean(nrmses_p, axis=0)  # (3,)
        row = {
            "block_id": meta["block_id"],
            "level": meta["level"],
            "realization": meta["realization"],
            "rmse_um_mean": float(np.mean(rmse_ch_mean)),
            "rmse_um_by_channel": [float(v) for v in rmse_ch_mean],
            "nrmse_mean": float(np.mean(nrmse_ch_mean)),
            "nrmse_by_channel": [float(v) for v in nrmse_ch_mean],
            "r2_block": float(1.0 - np.mean(mse_p) / max(np.mean(var_p), 1e-30)),
        }
        per_block.append(row)
        by_level[meta["level"]].append(row)

    level_summary = {}
    for lv in LEVELS:
        rows = by_level[lv]
        level_summary[lv] = {
            "n_blocks": len(rows),
            "rmse_um_mean": float(np.mean([r["rmse_um_mean"] for r in rows])),
            "rmse_um_by_channel": [
                float(np.mean([r["rmse_um_by_channel"][c] for r in rows])) for c in range(3)
            ],
            "nrmse_mean": float(np.mean([r["nrmse_mean"] for r in rows])),
            "nrmse_by_channel": [
                float(np.mean([r["nrmse_by_channel"][c] for r in rows])) for c in range(3)
            ],
            "r2_mean": float(np.mean([r["r2_block"] for r in rows])),
        }

    return {
        "n_blocks": n_blocks,
        "overall_rmse_um_mean": float(np.mean([r["rmse_um_mean"] for r in per_block])),
        "overall_nrmse_mean": float(np.mean([r["nrmse_mean"] for r in per_block])),
        "overall_r2_mean": float(np.mean([r["r2_block"] for r in per_block])),
        "by_level": level_summary,
        "per_block": per_block,
    }


def run_blind_holdout(
    data_dir: Path,
    freeze_manifest: Path,
    repo_root: Path,
    output_dir: Path,
) -> dict[str, Any]:
    t0 = time.time()
    # HARD GATE: Verify Etapa 0 freeze manifest SHA-256 BEFORE loading any data!
    freeze_receipt = verify_freeze_manifest(freeze_manifest, repo_root=repo_root, data_dir=data_dir)

    npz_path = data_dir / "fsm-benchmark-data" / "data" / "combined_data.npz"
    data = np.load(npz_path)

    # 1. Empirical instrument noise floor strictly from *_train P=2 repeatability
    noise_floor = compute_train_noise_floor(data)

    # 2. Gather ALL training realizations (R=6 x P=2 x 3 levels = 36 trajectories)
    u_train_list, y_train_list, bal_weights = [], [], []
    for lv in LEVELS:
        u_lv = data[f"u_{lv}_train"]
        y_lv = data[f"y_{lv}_train"]
        for r in range(u_lv.shape[2]):
            for p in range(u_lv.shape[3]):
                u_s = u_lv[:, :, r, p]
                y_s = y_lv[:, :, r, p]
                u_train_list.append(u_s)
                y_train_list.append(y_s)
                bal_weights.append(1.0 / float(np.sqrt(np.mean(u_s**2))))
    U_fit = np.stack(u_train_list, axis=1)  # (8192, 36, 3)
    Y_fit = np.stack(y_train_list, axis=1)

    # 3. Fit ALL frozen models strictly on *_train
    G_pool = estimate_bla_frf(u_train_list, y_train_list, EXC_BINS)
    ss_pool = fd_subspace_realize(
        G_pool[EXC_BINS], FREQS_RAD, q=FROZEN_CONFIG["q_subspace"], nx=FROZEN_CONFIG["nx_total"]
    )
    lure_main = fit_qicn_lure_feedback(
        ss_pool,
        U_fit,
        Y_fit,
        n_init=N_INIT,
        radii_y=FROZEN_CONFIG["lure_radii_y"],
        gamma_env=FROZEN_CONFIG["lure_gamma_env"],
        lam_rel=FROZEN_CONFIG["lure_lam_rel"],
        env_clip=FROZEN_CONFIG["lure_env_clip"],
    )

    G_bal = estimate_bla_frf(u_train_list, y_train_list, EXC_BINS, weights=bal_weights)
    ss_bal = fd_subspace_realize(
        G_bal[EXC_BINS], FREQS_RAD, q=FROZEN_CONFIG["q_subspace"], nx=FROZEN_CONFIG["nx_total"]
    )

    arx_model = fit_arx_mimo(
        u_train_list,
        y_train_list,
        na=FROZEN_CONFIG["arx_na"],
        nb=FROZEN_CONFIG["arx_nb"],
        t_start=N_INIT,
        lam_rel=FROZEN_CONFIG["arx_lam_rel"],
    )

    factorized_models = {}
    for name, groups in FROZEN_CONFIG["bipartitions"].items():
        factorized_models[name] = fit_partitioned_qicn_lure(
            u_train_list, y_train_list, U_fit, Y_fit, groups
        )

    y_train_mean = np.mean(Y_fit[N_INIT:], axis=(0, 1))  # (3,)

    # 4. SINGLE BLIND EVALUATION ON OFFICIAL *_test SPLIT (n=9 independent outer realizations)
    u_test_slots, y_test_slots, block_meta = [], [], []
    for lv in LEVELS:
        u_lv = data[f"u_{lv}_test"]  # (8192, 3, 3, 2)
        y_lv = data[f"y_{lv}_test"]
        for r in range(u_lv.shape[2]):
            block_meta.append({"block_id": f"{lv}_R{r+1}", "level": lv, "realization": r + 1})
            for p in range(u_lv.shape[3]):
                u_test_slots.append(u_lv[:, :, r, p])
                y_test_slots.append(y_lv[:, :, r, p])
    U_test = np.stack(u_test_slots, axis=1)  # (8192, 18, 3)
    Y_test = np.stack(y_test_slots, axis=1)
    Y_test_init_only = Y_test[:N_INIT].copy()

    predictions: dict[str, np.ndarray] = {}
    stability: dict[str, bool] = {}

    # Primary QICN_BIDIR_LURE & EQUAL_REPLICA (using ONLY U_test and Y_test[:100])
    yp_qicn, st_qicn = rollout_qicn_lure_closed_loop(
        ss_pool, lure_main, U_test, Y_test_init_only, n_init=N_INIT
    )
    predictions["QICN_BIDIR_LURE"] = yp_qicn
    stability["QICN_BIDIR_LURE"] = st_qicn

    yp_rep, st_rep = rollout_qicn_lure_closed_loop(
        ss_pool, lure_main, U_test, Y_test_init_only, n_init=N_INIT
    )
    predictions["EQUAL_REPLICA"] = yp_rep
    stability["EQUAL_REPLICA"] = st_rep

    # Linear coupled rivals
    x0_pool = fit_x0_batch(
        ss_pool["A"], ss_pool["B"], ss_pool["C"], ss_pool["D"], U_test[:N_INIT], Y_test_init_only
    )
    predictions["RIVAL_LINEAR_POOLED"] = sim_ss_batch(
        ss_pool["A"], ss_pool["B"], ss_pool["C"], ss_pool["D"], U_test, x0_pool
    )
    stability["RIVAL_LINEAR_POOLED"] = True

    x0_bal = fit_x0_batch(
        ss_bal["A"], ss_bal["B"], ss_bal["C"], ss_bal["D"], U_test[:N_INIT], Y_test_init_only
    )
    predictions["RIVAL_LINEAR_BALANCED"] = sim_ss_batch(
        ss_bal["A"], ss_bal["B"], ss_bal["C"], ss_bal["D"], U_test, x0_bal
    )
    stability["RIVAL_LINEAR_BALANCED"] = True

    # Coupled MIMO ARX rival
    arx_preds = [
        rollout_arx_mimo(arx_model, U_test[:, s, :], Y_test_init_only[:, s, :], n_init=N_INIT)
        for s in range(U_test.shape[1])
    ]
    predictions["RIVAL_ARX_MIMO"] = np.stack(arx_preds, axis=1)
    stability["RIVAL_ARX_MIMO"] = bool(
        arx_model["strictly_stable"] and np.all(np.isfinite(predictions["RIVAL_ARX_MIMO"]))
    )

    # Factorized equal-architecture bipartitions + diagonal
    for name, subs in factorized_models.items():
        yp_f, st_f = rollout_partitioned_qicn_lure(subs, U_test, Y_test_init_only)
        predictions[name] = yp_f
        stability[name] = st_f

    # Null constant training mean
    predictions["NULL_MEAN"] = np.broadcast_to(y_train_mean[None, None, :], Y_test.shape).copy()
    stability["NULL_MEAN"] = True

    # 5. Score every model per independent outer block
    model_scores = {
        name: score_predictions_by_block(Y_test, yp, block_meta)
        for name, yp in predictions.items()
    }

    # Compute Refuerzo-D style variance ratio (1 - MSE / MSE_null)
    null_mse = float(np.mean((Y_test[N_INIT:] - predictions["NULL_MEAN"][N_INIT:]) ** 2))
    variance_ratios = {
        name: float(1.0 - np.mean((Y_test[N_INIT:] - yp[N_INIT:]) ** 2) / max(null_mse, 1e-30))
        for name, yp in predictions.items()
    }

    # 6. Preregistered paired contrasts (per independent outer block, n=9, NRMSE scale)
    q_nrmse = [r["nrmse_mean"] for r in model_scores["QICN_BIDIR_LURE"]["per_block"]]
    rep_nrmse = [r["nrmse_mean"] for r in model_scores["EQUAL_REPLICA"]["per_block"]]
    lin_pool_nrmse = [r["nrmse_mean"] for r in model_scores["RIVAL_LINEAR_POOLED"]["per_block"]]
    lin_bal_nrmse = [r["nrmse_mean"] for r in model_scores["RIVAL_LINEAR_BALANCED"]["per_block"]]
    arx_nrmse = [r["nrmse_mean"] for r in model_scores["RIVAL_ARX_MIMO"]["per_block"]]
    bipart_names = ("FACTORIZED_BIPARTITION_0", "FACTORIZED_BIPARTITION_1", "FACTORIZED_BIPARTITION_2")
    best_bipart_nrmse = [
        min(model_scores[bn]["per_block"][i]["nrmse_mean"] for bn in bipart_names)
        for i in range(len(block_meta))
    ]
    diag_nrmse = [r["nrmse_mean"] for r in model_scores["FACTORIZED_DIAGONAL"]["per_block"]]

    deltas_map = {
        "H1_I_int_vs_best_bipartition": [b - q for b, q in zip(best_bipart_nrmse, q_nrmse)],
        "H2a_nonlinear_vs_linear_pooled": [l - q for l, q in zip(lin_pool_nrmse, q_nrmse)],
        "H2b_nonlinear_vs_linear_balanced": [l - q for l, q in zip(lin_bal_nrmse, q_nrmse)],
    }
    diagnostic_deltas = {
        "DIAG_vs_ARX_MIMO": [a - q for a, q in zip(arx_nrmse, q_nrmse)],
        "DIAG_vs_DIAGONAL": [d_val - q for d_val, q in zip(diag_nrmse, q_nrmse)],
        "CONTROL_EQUAL_REPLICA": [r - q for r, q in zip(rep_nrmse, q_nrmse)],
    }

    sign_flip_primary = {
        cid: exact_paired_sign_flip(vals) for cid, vals in deltas_map.items()
    }
    sign_flip_diag = {
        cid: exact_paired_sign_flip(vals) for cid, vals in diagnostic_deltas.items()
    }

    # 7. Invoke the repository's Node statistical bridge (operational-measurements.js + independent-block-inference.js)
    output_dir.mkdir(parents=True, exist_ok=True)
    node_in = {
        "campaign_id": "PASO_4A_1_CUBESPEC_FSM_2026-11-27",
        "alpha_family": FROZEN_CONFIG["alpha_family"],
        "instrument_noise_nrmse": noise_floor["mean_nrmse_floor"],
        "contrasts": [
            {
                "id": cid,
                "deltas": deltas_map[cid],
                "alpha": FROZEN_CONFIG["alpha_splits"][cid],
                "p_value_one_sided": sign_flip_primary[cid]["p_value_one_sided"],
                "range": [-1.0, 1.0],
            }
            for cid in deltas_map
        ],
    }
    node_in_path = output_dir / "INFERENCE_NODE_INPUT_4A_1.json"
    node_out_path = output_dir / "INFERENCE_NODE_4A_1.json"
    node_in_path.write_text(json.dumps(node_in, indent=2) + "\n", encoding="utf-8")

    node_script = SCRIPT_DIR / "evaluate-paso4a-inference.cjs"
    proc = subprocess.run(
        ["node", str(node_script), "--input", str(node_in_path), "--output", str(node_out_path)],
        capture_output=True,
        text=True,
        check=True,
    )
    node_inference = json.loads(node_out_path.read_text(encoding="utf-8"))

    # 8. Assemble full reproducible scientific receipt
    summary = {
        "schema": "qicn.paso4a-campaign-result.v1",
        "campaign_id": "PASO_4A_1_CUBESPEC_FSM_2026-11-27",
        "benchmark": {
            "name": "CubeSpec Fine Steering Mirror (FSM)",
            "source_repo": "https://github.com/merijnfloren/fsm-benchmark-data",
            "source_commit": "9389f33c0ee83d549c8c3a82fcb330ca706ab9e0",
            "archive_rel": "fsm-benchmark-data/data/combined_data.npz",
            "archive_sha256": sha256_file(npz_path),
            "fs_hz": 6400.0,
            "n_samples": N_SAMPLES,
            "n_init": N_INIT,
            "n_train_trajectories": len(u_train_list),
            "n_test_independent_blocks": len(block_meta),
            "periods_per_block": 2,
        },
        "governance": {
            "evidence_scope": "external_benchmark_empirical_evaluation_uncertified",
            "external_support_certified": False,
            "cn3_cable_cut_sham": "NOT_EXERCISED_IN_4A",
            "legacy_adjudicator_verdicts_unchanged": {
                "v26": "INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY",
                "v27": "BLOCKED_MULTIPLE_GATES",
                "v28": "BLOCKED_MULTIPLE_GATES",
                "v30": "BLOCKED_MULTIPLE_GATES",
                "v31": "BLOCKED_FOUNDATION_FIRST_GATES",
                "cn3_erased_history": False,
                "H4": -0.45,
                "empirical_or_protocol_bounded_targets": 16,
            },
            "freeze_receipt": freeze_receipt,
        },
        "frozen_config": FROZEN_CONFIG,
        "empirical_noise_floor": noise_floor,
        "contraction_certificates": {
            "QICN_BIDIR_LURE_linear_backbone": ss_pool["contraction"],
            "RIVAL_LINEAR_BALANCED_backbone": ss_bal["contraction"],
            "RIVAL_ARX_MIMO": {
                "rho": arx_model["rho"],
                "strictly_stable": arx_model["strictly_stable"],
                "n_params": arx_model["n_params"],
            },
            "QICN_LURE_feedback_port": {
                k: v for k, v in lure_main.items() if k != "K_fb"
            },
            "factorized_subsystems": {
                name: [
                    {"channels": s["channels"], "contraction": s["ss"]["contraction"]}
                    for s in subs
                ]
                for name, subs in factorized_models.items()
            },
        },
        "rollout_stability": stability,
        "variance_ratios": variance_ratios,
        "model_scores": model_scores,
        "primary_contrasts_nrmse": {
            cid: {
                "alpha": FROZEN_CONFIG["alpha_splits"][cid],
                "deltas_by_block": [
                    {"block_id": block_meta[i]["block_id"], "delta_nrmse": float(deltas_map[cid][i])}
                    for i in range(len(block_meta))
                ],
                "sign_flip": sign_flip_primary[cid],
                "node_inference": node_inference["contrasts"][cid],
            }
            for cid in deltas_map
        },
        "diagnostic_contrasts_nrmse": {
            cid: {
                "deltas_by_block": [
                    {
                        "block_id": block_meta[i]["block_id"],
                        "delta_nrmse": float(diagnostic_deltas[cid][i]),
                    }
                    for i in range(len(block_meta))
                ],
                "sign_flip": sign_flip_diag[cid],
            }
            for cid in diagnostic_deltas
        },
        "runtime_seconds": round(time.time() - t0, 3),
        "node_bridge_stderr": proc.stderr.strip(),
    }

    res_path = output_dir / "RESULTADOS_4A_1_CUBESPEC_FSM.json"
    res_path.write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    return summary


def main() -> None:
    parser = argparse.ArgumentParser(description="Run Paso 4A-1 CubeSpec FSM blind evaluation.")
    parser.add_argument(
        "--data-dir",
        default=os.environ.get("QICN_EXTERNAL_DATA_DIR", ""),
        help="External data root containing fsm-benchmark-data/data/combined_data.npz",
    )
    parser.add_argument(
        "--freeze-manifest",
        required=True,
        help="Path to FREEZE_MANIFEST_4A_1.json (mandatory SHA-256 verification gate)",
    )
    parser.add_argument(
        "--output-dir",
        required=True,
        help="Output directory for JSON results",
    )
    args = parser.parse_args()
    if not args.data_dir:
        raise SystemExit("ERROR: --data-dir or QICN_EXTERNAL_DATA_DIR is required.")
    repo_root = Path(__file__).resolve().parents[3]
    summary = run_blind_holdout(
        data_dir=Path(args.data_dir),
        freeze_manifest=Path(args.freeze_manifest),
        repo_root=repo_root,
        output_dir=Path(args.output_dir),
    )
    print(
        json.dumps(
            {
                "campaign_id": summary["campaign_id"],
                "external_support_certified": summary["governance"]["external_support_certified"],
                "runtime_seconds": summary["runtime_seconds"],
                "overall_rmse_um": {
                    k: round(v["overall_rmse_um_mean"], 4)
                    for k, v in summary["model_scores"].items()
                },
                "overall_nrmse_pct": {
                    k: round(100.0 * v["overall_nrmse_mean"], 2)
                    for k, v in summary["model_scores"].items()
                },
                "verdicts": {
                    k: v["node_inference"]["verdict"]
                    for k, v in summary["primary_contrasts_nrmse"].items()
                },
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
