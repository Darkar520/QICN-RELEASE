#!/usr/bin/env python3
"""Paso 4A-3 External Empirical Campaign Runner: F-16 Ground Vibration Test (GVT).

Evaluates the exact same QICN_BIDIR_LURE engine (paso4a_core.py: McKelvey FD-Subspace
strictly contractive state-space + closed-loop bidirectional Lur'e feedback with
1-Lipschitz convex-projection Prandtl-Ishlinskii operators and contractive causal
vibration-energy envelope) on the full-scale F-16 aircraft GVT benchmark across
low->mid->high shaker force levels and both multisine & swept-sine waveforms.

Strictly enforces Etapa 0 freeze manifest SHA-256 verification before accessing any
*_Validation.csv file.

Portable: contains zero machine-specific paths.
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from typing import Any, Sequence

import numpy as np

SCRIPT_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(SCRIPT_DIR))

from paso4a_core import (  # noqa: E402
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

N_PER = 8192
N_INIT = 50
FS_HZ = 400.0
EXC_BINS = np.arange(37, 308)  # 1.81 Hz .. 14.99 Hz excited structural band
FREQS_RAD = 2.0 * np.pi * EXC_BINS / N_PER

TRAIN_MSINE_FILES = (
    "F16Data_FullMSine_Level1.csv",
    "F16Data_FullMSine_Level3.csv",
    "F16Data_FullMSine_Level5.csv",
    "F16Data_FullMSine_Level7.csv",
)

BLIND_TEST_FILES = (
    ("FullMSine_L2_Val", "F16Data_FullMSine_Level2_Validation.csv", "multisine", "low_mid"),
    ("FullMSine_L4_Val", "F16Data_FullMSine_Level4_Validation.csv", "multisine", "mid"),
    ("FullMSine_L6_Val", "F16Data_FullMSine_Level6_Validation.csv", "multisine", "high"),
    ("SineSw_L2_Val", "F16Data_SineSw_Level2_Validation.csv", "sinesweep", "low_mid"),
    ("SineSw_L4_Val", "F16Data_SineSw_Level4_Validation.csv", "sinesweep", "mid"),
    ("SineSw_L6_Val", "F16Data_SineSw_Level6_Validation.csv", "sinesweep", "high"),
)

# Frozen Etapa 0 hyperparameters (calibrated strictly on non-Validation train files)
FROZEN_CONFIG = {
    "q_subspace": 30,
    "nx_total": 12,
    "nx_per_sensor_factorized": 4,
    "n_init": N_INIT,
    "lure_radii_y": [0.15, 0.45, 1.0, 2.0],
    "lure_gamma_env": 0.01,
    "lure_env_clip": 9.0,
    "lure_lam_rel": 0.01,
    "arx_na": 16,
    "arx_nb": 16,
    "arx_lam_rel": 1e-4,
    "alpha_family": 0.05,
    "alpha_splits": {
        "H2a_nonlinear_vs_linear_pooled": 0.017,
        "H2b_nonlinear_vs_linear_balanced": 0.017,
        "H1_coupled_sensors_vs_independent_siso": 0.016,
    },
}


def load_f16_csv(path: Path) -> tuple[np.ndarray, np.ndarray]:
    """Load Force (N, 1) and 3 Accelerations (N, 3) from an F-16 benchmark CSV."""
    rows = []
    with path.open("r", encoding="utf-8") as fh:
        fh.readline()
        for line in fh:
            s = line.strip()
            if not s:
                continue
            parts = s.split(",")
            if len(parts) < 5 or not parts[0]:
                continue
            rows.append((float(parts[0]), float(parts[2]), float(parts[3]), float(parts[4])))
    arr = np.asarray(rows, dtype=np.float64)
    return arr[:, 0:1], arr[:, 1:4]


def compute_train_noise_floor(bench_dir: Path) -> dict[str, Any]:
    """Estimate empirical period-to-period non-repeatability strictly on train FullMSine."""
    per_level = {}
    floors = []
    for fname in TRAIN_MSINE_FILES:
        u, y = load_f16_csv(bench_dir / fname)
        Up = u.reshape(9, N_PER, 1)[2:]
        Yp = y.reshape(9, N_PER, 3)[2:]
        y_diff = np.sqrt(np.mean(np.diff(Yp, axis=0) ** 2, axis=(0, 1))) / np.sqrt(2.0)
        y_std = np.std(Yp, axis=(0, 1))
        nrmse = y_diff / y_std
        per_level[fname] = {
            "force_rms_N": float(np.sqrt(np.mean(Up**2))),
            "noise_nrmse_by_sensor": [float(v) for v in nrmse],
            "noise_nrmse_mean": float(np.mean(nrmse)),
        }
        floors.append(float(np.mean(nrmse)))
    return {
        "source": "train_only_FullMSine_L1_L3_L5_L7_steady_state_periods_2..8",
        "per_level": per_level,
        "mean_nrmse_floor": float(np.mean(floors)),
        "linear_regime_L1_L3_mean_nrmse": float(np.mean(floors[:2])),
        "nonlinear_rattling_L5_L7_mean_nrmse": float(np.mean(floors[2:])),
    }


def score_f16_block(Y_true: np.ndarray, Y_pred: np.ndarray) -> dict[str, Any]:
    """Score a single F-16 experimental test run (T, Batch, 3) into one block scalar."""
    # Y_true, Y_pred: (T, B, 3) where B=7 periods for multisine or B=1 for sinesweep
    rmses_b, nrmses_b, mse_b, var_b = [], [], [], []
    for b in range(Y_true.shape[1]):
        yt = Y_true[N_INIT:, b, :]
        yp = Y_pred[N_INIT:, b, :]
        err = yt - yp
        rmse_s = np.sqrt(np.mean(err**2, axis=0))
        std_s = np.std(yt, axis=0)
        rmses_b.append(rmse_s)
        nrmses_b.append(rmse_s / std_s)
        mse_b.append(np.mean(err**2))
        var_b.append(np.mean((yt - np.mean(yt, axis=0)) ** 2))
    rmse_s_mean = np.mean(rmses_b, axis=0)
    nrmse_s_mean = np.mean(nrmses_b, axis=0)
    return {
        "rmse_mean": float(np.mean(rmse_s_mean)),
        "rmse_by_sensor": [float(v) for v in rmse_s_mean],
        "nrmse_mean": float(np.mean(nrmse_s_mean)),
        "nrmse_by_sensor": [float(v) for v in nrmse_s_mean],
        "r2_block": float(1.0 - np.mean(mse_b) / max(np.mean(var_b), 1e-30)),
    }


def run_negative_controls(
    data_dir: Path, freeze_manifest: Path, repo_root: Path, output_path: Path
) -> dict[str, Any]:
    """Run NC-1..NC-4 strictly WITHOUT touching any *_Validation.csv file."""
    bench_dir = data_dir / "f16-gvt" / "extracted" / "F16GVT_Files" / "BenchmarkData"

    # NC-1: Synthetic purely linear SISO->3-sensor resonant aircraft (zero nonlinearity!)
    # QICN_BIDIR_LURE must NOT claim false nonlinear gain over linear FD-SS on purely linear data!
    rng = np.random.default_rng(20261129)
    N_syn = 4096
    exc_syn = np.arange(18, 154)
    w_syn = 2.0 * np.pi * exc_syn / N_syn
    # 2nd-order lightly damped linear modes
    A_s = np.array(
        [
            [1.92, -0.94, 0.0, 0.0],
            [1.0, 0.0, 0.0, 0.0],
            [0.0, 0.0, 1.85, -0.92],
            [0.0, 0.0, 1.0, 0.0],
        ],
        dtype=np.float64,
    )
    B_s = np.array([[1.0], [0.0], [0.7], [0.0]], dtype=np.float64)
    C_s = np.array([[0.4, 0.1, 0.2, 0.0], [0.2, 0.0, 0.5, 0.1], [0.3, -0.1, 0.4, 0.0]], dtype=np.float64)
    D_s = np.zeros((3, 1), dtype=np.float64)

    def _make_u(amp: float) -> np.ndarray:
        U = np.zeros((N_syn // 2 + 1, 1), dtype=np.complex128)
        U[exc_syn, 0] = np.exp(1j * rng.uniform(0, 2 * np.pi, size=len(exc_syn)))
        u = np.fft.irfft(U, n=N_syn, axis=0)
        return u / np.std(u) * amp

    u_tr_s, y_tr_s = [], []
    for amp in (1.0, 3.0, 6.0):
        for _ in range(3):
            u = _make_u(amp)
            y = sim_ss_batch(A_s, B_s, C_s, D_s, u[:, None, :])[:, 0, :] + rng.normal(
                0.0, 0.02 * amp, size=(N_syn, 3)
            )
            u_tr_s.append(u)
            y_tr_s.append(y)
    u_ev_s, y_ev_s = [], []
    for amp in (1.5, 4.0, 5.5):
        for _ in range(2):
            u = _make_u(amp)
            y = sim_ss_batch(A_s, B_s, C_s, D_s, u[:, None, :])[:, 0, :] + rng.normal(
                0.0, 0.02 * amp, size=(N_syn, 3)
            )
            u_ev_s.append(u)
            y_ev_s.append(y)
    G_s = estimate_bla_frf(u_tr_s, y_tr_s, exc_syn)
    ss_s = fd_subspace_realize(G_s[exc_syn], w_syn, q=16, nx=6)
    lure_s = fit_qicn_lure_feedback(
        ss_s,
        np.stack(u_tr_s, axis=1),
        np.stack(y_tr_s, axis=1),
        n_init=N_INIT,
        lam_rel=FROZEN_CONFIG["lure_lam_rel"],
        gamma_env=FROZEN_CONFIG["lure_gamma_env"],
    )
    Ue_s = np.stack(u_ev_s, axis=1)
    Ye_s = np.stack(y_ev_s, axis=1)
    x0_s = fit_x0_batch(ss_s["A"], ss_s["B"], ss_s["C"], ss_s["D"], Ue_s[:N_INIT], Ye_s[:N_INIT])
    Yl_s = sim_ss_batch(ss_s["A"], ss_s["B"], ss_s["C"], ss_s["D"], Ue_s, x0_s)
    Yq_s, st_s = rollout_qicn_lure_closed_loop(ss_s, lure_s, Ue_s, Ye_s[:N_INIT], n_init=N_INIT)
    d_nc1 = []
    for b in range(Ue_s.shape[1]):
        el = float(np.mean(np.sqrt(np.mean((Ye_s[N_INIT:, b] - Yl_s[N_INIT:, b]) ** 2, axis=0)) / np.std(Ye_s[N_INIT:, b], axis=0)))
        eq = float(np.mean(np.sqrt(np.mean((Ye_s[N_INIT:, b] - Yq_s[N_INIT:, b]) ** 2, axis=0)) / np.std(Ye_s[N_INIT:, b], axis=0)))
        d_nc1.append(el - eq)
    sf_nc1 = exact_paired_sign_flip(d_nc1)
    nc1 = {
        "control_id": "NC-1_SYNTHETIC_PURE_LINEAR_CONTROL",
        "pass": bool(st_s and sf_nc1["mean_delta"] <= 0.005 and sf_nc1["p_value_one_sided"] > 0.05),
        "mean_delta_linear_minus_qicn": sf_nc1["mean_delta"],
        "p_value_one_sided": sf_nc1["p_value_one_sided"],
    }

    # NC-2 & NC-3 on real F-16 train-only files (fit on L1,L3,L7 -> eval on L5 ONLY!)
    u_tr, y_tr, w_b = [], [], []
    for lv in (1, 3, 7):
        u, y = load_f16_csv(bench_dir / f"F16Data_FullMSine_Level{lv}.csv")
        Up = u.reshape(9, N_PER, 1)[2:]
        Yp = y.reshape(9, N_PER, 3)[2:]
        for k in range(Up.shape[0]):
            u_tr.append(Up[k])
            y_tr.append(Yp[k])
            w_b.append(1.0 / float(np.sqrt(np.mean(Up[k] ** 2))))
    G_b = estimate_bla_frf(u_tr, y_tr, EXC_BINS, weights=w_b)
    ss_b = fd_subspace_realize(
        G_b[EXC_BINS], FREQS_RAD, q=FROZEN_CONFIG["q_subspace"], nx=FROZEN_CONFIG["nx_total"]
    )
    lure_b = fit_qicn_lure_feedback(
        ss_b,
        np.stack(u_tr, axis=1),
        np.stack(y_tr, axis=1),
        n_init=N_INIT,
        radii_y=FROZEN_CONFIG["lure_radii_y"],
        gamma_env=FROZEN_CONFIG["lure_gamma_env"],
        lam_rel=FROZEN_CONFIG["lure_lam_rel"],
    )
    u5, y5 = load_f16_csv(bench_dir / "F16Data_FullMSine_Level5.csv")
    U5 = u5.reshape(9, N_PER, 1)[2:].transpose(1, 0, 2)
    Y5 = y5.reshape(9, N_PER, 3)[2:].transpose(1, 0, 2)
    Ya, sta = rollout_qicn_lure_closed_loop(ss_b, lure_b, U5, Y5[:N_INIT], n_init=N_INIT)
    Yb, stb = rollout_qicn_lure_closed_loop(ss_b, lure_b, U5, Y5[:N_INIT], n_init=N_INIT)
    max_diff = float(np.max(np.abs(Ya - Yb)))
    nc2 = {
        "control_id": "NC-2_EQUAL_REPLICA_CONTROL",
        "pass": bool(sta and stb and max_diff == 0.0),
        "max_abs_diff": max_diff,
        "scope": "f16_train_only_L1_L3_L7_to_L5",
    }

    # NC-3: Time-reversed / shifted input sham on FullMSine_Level5
    U5_sham = U5[::-1].copy()
    Y_sham, st_sh = rollout_qicn_lure_closed_loop(ss_b, lure_b, U5_sham, Y5[:N_INIT], n_init=N_INIT)
    y_mean = np.mean(np.stack(y_tr, axis=1)[N_INIT:], axis=(0, 1))
    null_mse = float(np.mean((Y5[N_INIT:] - y_mean[None, None, :]) ** 2))
    true_vr = float(1.0 - np.mean((Y5[N_INIT:] - Ya[N_INIT:]) ** 2) / null_mse)
    sham_vr = float(1.0 - np.mean((Y5[N_INIT:] - Y_sham[N_INIT:]) ** 2) / null_mse)
    nc3 = {
        "control_id": "NC-3_INPUT_TIME_REVERSED_SHAM",
        "pass": bool(st_sh and true_vr >= 0.70 and sham_vr <= 0.10),
        "matched_input_variance_ratio": true_vr,
        "sham_variance_ratio": sham_vr,
        "scope": "f16_train_only_L1_L3_L7_to_L5",
    }

    # NC-4: Tamper digest control
    manifest = json.loads(freeze_manifest.read_text(encoding="utf-8"))
    orig = manifest["files"][0]["sha256"]
    manifest["files"][0]["sha256"] = ("0" if orig[0] != "0" else "1") + orig[1:]
    rejected = False
    err_msg = ""
    with tempfile.TemporaryDirectory() as tmpdir:
        tp = Path(tmpdir) / "TAMPERED.json"
        tp.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
        try:
            verify_freeze_manifest(tp, repo_root=repo_root, data_dir=data_dir)
        except ValueError as exc:
            rejected = True
            err_msg = str(exc)
    clean = verify_freeze_manifest(freeze_manifest, repo_root=repo_root, data_dir=data_dir)
    nc4 = {
        "control_id": "NC-4_TAMPER_DIGEST_CONTROL",
        "pass": bool(rejected and clean["all_verified"]),
        "tamper_rejected": rejected,
        "rejection_message": err_msg,
        "clean_manifest_verified_files": clean["verified_files"],
    }

    controls = [nc1, nc2, nc3, nc4]
    report = {
        "schema": "qicn.paso4a-negative-controls.v1",
        "campaign_id": "PASO_4A_3_F16_GVT_2026-11-27",
        "validation_split_accessed": False,
        "external_support_certified": False,
        "all_controls_passed": all(c["pass"] for c in controls),
        "controls_passed": sum(1 for c in controls if c["pass"]),
        "controls_total": len(controls),
        "controls": controls,
    }
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


def run_blind_holdout(
    data_dir: Path, freeze_manifest: Path, repo_root: Path, output_dir: Path
) -> dict[str, Any]:
    t0 = time.time()
    freeze_receipt = verify_freeze_manifest(freeze_manifest, repo_root=repo_root, data_dir=data_dir)

    bench_dir = data_dir / "f16-gvt" / "extracted" / "F16GVT_Files" / "BenchmarkData"
    noise_floor = compute_train_noise_floor(bench_dir)

    # Fit strictly on all 4 train FullMSine levels (L1, L3, L5, L7 -> 28 steady-state periods)
    u_train, y_train, w_bal = [], [], []
    u_low, y_low = [], []
    for idx_lv, fname in enumerate(TRAIN_MSINE_FILES):
        u, y = load_f16_csv(bench_dir / fname)
        Up = u.reshape(9, N_PER, 1)[2:]
        Yp = y.reshape(9, N_PER, 3)[2:]
        for k in range(Up.shape[0]):
            u_train.append(Up[k])
            y_train.append(Yp[k])
            w_bal.append(1.0 / float(np.sqrt(np.mean(Up[k] ** 2))))
            if idx_lv == 0:  # Level 1 linear regime only
                u_low.append(Up[k])
                y_low.append(Yp[k])
    U_fit = np.stack(u_train, axis=1)  # (8192, 28, 1)
    Y_fit = np.stack(y_train, axis=1)  # (8192, 28, 3)

    # 1. Coupled contractive backbones
    G_pool = estimate_bla_frf(u_train, y_train, EXC_BINS)
    ss_pool = fd_subspace_realize(
        G_pool[EXC_BINS], FREQS_RAD, q=FROZEN_CONFIG["q_subspace"], nx=FROZEN_CONFIG["nx_total"]
    )
    G_bal = estimate_bla_frf(u_train, y_train, EXC_BINS, weights=w_bal)
    ss_bal = fd_subspace_realize(
        G_bal[EXC_BINS], FREQS_RAD, q=FROZEN_CONFIG["q_subspace"], nx=FROZEN_CONFIG["nx_total"]
    )
    G_low = estimate_bla_frf(u_low, y_low, EXC_BINS)
    ss_low = fd_subspace_realize(
        G_low[EXC_BINS], FREQS_RAD, q=FROZEN_CONFIG["q_subspace"], nx=FROZEN_CONFIG["nx_total"]
    )

    # 2. QICN_BIDIR_LURE coupled across all 3 wing/payload accelerometers
    lure_coupled = fit_qicn_lure_feedback(
        ss_bal,
        U_fit,
        Y_fit,
        n_init=N_INIT,
        radii_y=FROZEN_CONFIG["lure_radii_y"],
        gamma_env=FROZEN_CONFIG["lure_gamma_env"],
        lam_rel=FROZEN_CONFIG["lure_lam_rel"],
        env_clip=FROZEN_CONFIG["lure_env_clip"],
    )

    # 3. Factorized independent SISO sensors {a1}|{a2}|{a3} (nx=4 each -> total nx=12!)
    siso_models = []
    for s_idx in range(3):
        G_s = estimate_bla_frf(u_train, [y[:, [s_idx]] for y in y_train], EXC_BINS, weights=w_bal)
        ss_s = fd_subspace_realize(
            G_s[EXC_BINS],
            FREQS_RAD,
            q=FROZEN_CONFIG["q_subspace"],
            nx=FROZEN_CONFIG["nx_per_sensor_factorized"],
        )
        lure_s = fit_qicn_lure_feedback(
            ss_s,
            U_fit,
            Y_fit[:, :, [s_idx]],
            n_init=N_INIT,
            radii_y=FROZEN_CONFIG["lure_radii_y"],
            gamma_env=FROZEN_CONFIG["lure_gamma_env"],
            lam_rel=FROZEN_CONFIG["lure_lam_rel"],
            env_clip=FROZEN_CONFIG["lure_env_clip"],
        )
        siso_models.append({"sensor": s_idx, "ss": ss_s, "lure": lure_s})

    # 4. Coupled ARX rival
    arx_model = fit_arx_mimo(
        u_train,
        y_train,
        na=FROZEN_CONFIG["arx_na"],
        nb=FROZEN_CONFIG["arx_nb"],
        t_start=N_INIT,
        lam_rel=FROZEN_CONFIG["arx_lam_rel"],
    )
    y_train_mean = np.mean(Y_fit[N_INIT:], axis=(0, 1))

    # 5. SINGLE BLIND EVALUATION ON ALL 6 OFFICIAL *_Validation.csv FILES
    model_names = (
        "QICN_BIDIR_LURE",
        "EQUAL_REPLICA",
        "RIVAL_LINEAR_POOLED",
        "RIVAL_LINEAR_BALANCED",
        "RIVAL_LINEAR_LOW_FORCE",
        "FACTORIZED_INDEPENDENT_SENSORS",
        "RIVAL_ARX_MIMO",
        "NULL_MEAN",
    )
    per_block_scores: dict[str, list[dict[str, Any]]] = {m: [] for m in model_names}
    stability: dict[str, bool] = {m: True for m in model_names}
    mse_acc: dict[str, list[float]] = {m: [] for m in model_names}
    null_mse_list: list[float] = []

    for block_id, fname, waveform, regime in BLIND_TEST_FILES:
        u_raw, y_raw = load_f16_csv(bench_dir / fname)
        if waveform == "multisine":
            U_ev = u_raw.reshape(9, N_PER, 1)[2:].transpose(1, 0, 2)  # (8192, 7, 1)
            Y_ev = y_raw.reshape(9, N_PER, 3)[2:].transpose(1, 0, 2)
        else:
            U_ev = u_raw[:, None, :]  # (108477, 1, 1)
            Y_ev = y_raw[:, None, :]
        Y_init = Y_ev[:N_INIT].copy()
        force_rms = float(np.sqrt(np.mean(U_ev**2)))

        preds: dict[str, np.ndarray] = {}
        yp_q, st_q = rollout_qicn_lure_closed_loop(ss_bal, lure_coupled, U_ev, Y_init, n_init=N_INIT)
        preds["QICN_BIDIR_LURE"] = yp_q
        stability["QICN_BIDIR_LURE"] = stability["QICN_BIDIR_LURE"] and st_q

        yp_r, st_r = rollout_qicn_lure_closed_loop(ss_bal, lure_coupled, U_ev, Y_init, n_init=N_INIT)
        preds["EQUAL_REPLICA"] = yp_r
        stability["EQUAL_REPLICA"] = stability["EQUAL_REPLICA"] and st_r

        for name, ss_m in (
            ("RIVAL_LINEAR_POOLED", ss_pool),
            ("RIVAL_LINEAR_BALANCED", ss_bal),
            ("RIVAL_LINEAR_LOW_FORCE", ss_low),
        ):
            x0 = fit_x0_batch(ss_m["A"], ss_m["B"], ss_m["C"], ss_m["D"], U_ev[:N_INIT], Y_init)
            preds[name] = sim_ss_batch(ss_m["A"], ss_m["B"], ss_m["C"], ss_m["D"], U_ev, x0)

        yp_siso = np.zeros_like(Y_ev)
        st_siso = True
        for sm in siso_models:
            s_idx = sm["sensor"]
            ys_p, st_s = rollout_qicn_lure_closed_loop(
                sm["ss"], sm["lure"], U_ev, Y_init[:, :, [s_idx]], n_init=N_INIT
            )
            yp_siso[:, :, [s_idx]] = ys_p
            st_siso = st_siso and st_s
        preds["FACTORIZED_INDEPENDENT_SENSORS"] = yp_siso
        stability["FACTORIZED_INDEPENDENT_SENSORS"] = stability["FACTORIZED_INDEPENDENT_SENSORS"] and st_siso

        arx_slots = [
            rollout_arx_mimo(arx_model, U_ev[:, b, :], Y_init[:, b, :], n_init=N_INIT)
            for b in range(U_ev.shape[1])
        ]
        preds["RIVAL_ARX_MIMO"] = np.stack(arx_slots, axis=1)
        stability["RIVAL_ARX_MIMO"] = stability["RIVAL_ARX_MIMO"] and bool(
            arx_model["strictly_stable"] and np.all(np.isfinite(preds["RIVAL_ARX_MIMO"]))
        )

        preds["NULL_MEAN"] = np.broadcast_to(y_train_mean[None, None, :], Y_ev.shape).copy()

        null_mse_b = float(np.mean((Y_ev[N_INIT:] - preds["NULL_MEAN"][N_INIT:]) ** 2))
        null_mse_list.append(null_mse_b)
        for m in model_names:
            sc = score_f16_block(Y_ev, preds[m])
            sc.update(
                {
                    "block_id": block_id,
                    "file": fname,
                    "waveform": waveform,
                    "force_regime": regime,
                    "force_rms_N": force_rms,
                }
            )
            per_block_scores[m].append(sc)
            mse_acc[m].append(float(np.mean((Y_ev[N_INIT:] - preds[m][N_INIT:]) ** 2)))

    model_scores = {
        m: {
            "n_blocks": len(rows),
            "overall_rmse_mean": float(np.mean([r["rmse_mean"] for r in rows])),
            "overall_nrmse_mean": float(np.mean([r["nrmse_mean"] for r in rows])),
            "multisine_nrmse_mean": float(
                np.mean([r["nrmse_mean"] for r in rows if r["waveform"] == "multisine"])
            ),
            "sinesweep_nrmse_mean": float(
                np.mean([r["nrmse_mean"] for r in rows if r["waveform"] == "sinesweep"])
            ),
            "per_block": rows,
        }
        for m, rows in per_block_scores.items()
    }
    tot_null = float(np.mean(null_mse_list))
    variance_ratios = {
        m: float(1.0 - float(np.mean(mse_acc[m])) / max(tot_null, 1e-30)) for m in model_names
    }

    # Preregistered paired contrasts (n=6 independent official validation experiments)
    q_n = [r["nrmse_mean"] for r in per_block_scores["QICN_BIDIR_LURE"]]
    lp_n = [r["nrmse_mean"] for r in per_block_scores["RIVAL_LINEAR_POOLED"]]
    lb_n = [r["nrmse_mean"] for r in per_block_scores["RIVAL_LINEAR_BALANCED"]]
    ll_n = [r["nrmse_mean"] for r in per_block_scores["RIVAL_LINEAR_LOW_FORCE"]]
    si_n = [r["nrmse_mean"] for r in per_block_scores["FACTORIZED_INDEPENDENT_SENSORS"]]
    ar_n = [r["nrmse_mean"] for r in per_block_scores["RIVAL_ARX_MIMO"]]
    rp_n = [r["nrmse_mean"] for r in per_block_scores["EQUAL_REPLICA"]]

    deltas_map = {
        "H2a_nonlinear_vs_linear_pooled": [a - b for a, b in zip(lp_n, q_n)],
        "H2b_nonlinear_vs_linear_balanced": [a - b for a, b in zip(lb_n, q_n)],
        "H1_coupled_sensors_vs_independent_siso": [a - b for a, b in zip(si_n, q_n)],
    }
    diag_deltas = {
        "DIAG_vs_LINEAR_LOW_FORCE": [a - b for a, b in zip(ll_n, q_n)],
        "DIAG_vs_ARX_MIMO": [a - b for a, b in zip(ar_n, q_n)],
        "CONTROL_EQUAL_REPLICA": [a - b for a, b in zip(rp_n, q_n)],
    }
    sf_primary = {cid: exact_paired_sign_flip(vals) for cid, vals in deltas_map.items()}
    sf_diag = {cid: exact_paired_sign_flip(vals) for cid, vals in diag_deltas.items()}

    output_dir.mkdir(parents=True, exist_ok=True)
    node_in = {
        "campaign_id": "PASO_4A_3_F16_GVT_2026-11-27",
        "alpha_family": FROZEN_CONFIG["alpha_family"],
        "instrument_noise_nrmse": noise_floor["mean_nrmse_floor"],
        "contrasts": [
            {
                "id": cid,
                "deltas": deltas_map[cid],
                "alpha": FROZEN_CONFIG["alpha_splits"][cid],
                "p_value_one_sided": sf_primary[cid]["p_value_one_sided"],
                "range": [-1.0, 1.0],
            }
            for cid in deltas_map
        ],
    }
    node_in_path = output_dir / "INFERENCE_NODE_INPUT_4A_3.json"
    node_out_path = output_dir / "INFERENCE_NODE_4A_3.json"
    node_in_path.write_text(json.dumps(node_in, indent=2) + "\n", encoding="utf-8")

    proc = subprocess.run(
        [
            "node",
            str(SCRIPT_DIR / "evaluate-paso4a-inference.cjs"),
            "--input",
            str(node_in_path),
            "--output",
            str(node_out_path),
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    node_inf = json.loads(node_out_path.read_text(encoding="utf-8"))

    summary = {
        "schema": "qicn.paso4a-campaign-result.v1",
        "campaign_id": "PASO_4A_3_F16_GVT_2026-11-27",
        "benchmark": {
            "name": "F-16 Aircraft Ground Vibration Test (GVT)",
            "source_doi": "10.4121/12954911",
            "archive_rel": "f16-gvt/F16GVT_Files.zip",
            "archive_sha256": sha256_file(data_dir / "f16-gvt" / "F16GVT_Files.zip"),
            "fs_hz": FS_HZ,
            "n_init": N_INIT,
            "n_train_multisine_levels": len(TRAIN_MSINE_FILES),
            "n_blind_validation_experiments": len(BLIND_TEST_FILES),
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
            "QICN_BIDIR_LURE_backbone_balanced": ss_bal["contraction"],
            "RIVAL_LINEAR_POOLED_backbone": ss_pool["contraction"],
            "RIVAL_LINEAR_LOW_FORCE_backbone": ss_low["contraction"],
            "QICN_LURE_feedback_port": {k: v for k, v in lure_coupled.items() if k != "K_fb"},
            "FACTORIZED_SISO_backbones": [sm["ss"]["contraction"] for sm in siso_models],
            "RIVAL_ARX_MIMO": {
                "rho": arx_model["rho"],
                "strictly_stable": arx_model["strictly_stable"],
                "n_params": arx_model["n_params"],
            },
        },
        "rollout_stability": stability,
        "variance_ratios": variance_ratios,
        "model_scores": model_scores,
        "primary_contrasts_nrmse": {
            cid: {
                "alpha": FROZEN_CONFIG["alpha_splits"][cid],
                "deltas_by_block": [
                    {"block_id": BLIND_TEST_FILES[i][0], "delta_nrmse": float(deltas_map[cid][i])}
                    for i in range(len(BLIND_TEST_FILES))
                ],
                "sign_flip": sf_primary[cid],
                "node_inference": node_inf["contrasts"][cid],
            }
            for cid in deltas_map
        },
        "diagnostic_contrasts_nrmse": {
            cid: {
                "deltas_by_block": [
                    {"block_id": BLIND_TEST_FILES[i][0], "delta_nrmse": float(diag_deltas[cid][i])}
                    for i in range(len(BLIND_TEST_FILES))
                ],
                "sign_flip": sf_diag[cid],
            }
            for cid in diag_deltas
        },
        "runtime_seconds": round(time.time() - t0, 3),
        "node_bridge_stderr": proc.stderr.strip(),
    }

    (output_dir / "RESULTADOS_4A_3_F16_GVT.json").write_text(
        json.dumps(summary, indent=2) + "\n", encoding="utf-8"
    )
    return summary


def main() -> None:
    parser = argparse.ArgumentParser(description="Paso 4A-3 F-16 GVT runner.")
    parser.add_argument("--data-dir", default=os.environ.get("QICN_EXTERNAL_DATA_DIR", ""))
    parser.add_argument("--freeze-manifest", required=True)
    parser.add_argument("--output-dir", required=True)
    parser.add_argument("--mode", choices=("negative_controls", "blind_holdout"), required=True)
    args = parser.parse_args()
    if not args.data_dir:
        raise SystemExit("ERROR: --data-dir or QICN_EXTERNAL_DATA_DIR is required.")
    repo_root = Path(__file__).resolve().parents[3]
    out_dir = Path(args.output_dir)

    if args.mode == "negative_controls":
        rep = run_negative_controls(
            data_dir=Path(args.data_dir),
            freeze_manifest=Path(args.freeze_manifest),
            repo_root=repo_root,
            output_path=out_dir / "NEGATIVE_CONTROLS_4A_3.json",
        )
        print(json.dumps(rep, indent=2))
        if not rep["all_controls_passed"]:
            raise SystemExit(1)
        return

    summary = run_blind_holdout(
        data_dir=Path(args.data_dir),
        freeze_manifest=Path(args.freeze_manifest),
        repo_root=repo_root,
        output_dir=out_dir,
    )
    print(
        json.dumps(
            {
                "campaign_id": summary["campaign_id"],
                "external_support_certified": summary["governance"]["external_support_certified"],
                "runtime_seconds": summary["runtime_seconds"],
                "overall_nrmse_pct": {
                    k: round(100.0 * v["overall_nrmse_mean"], 2)
                    for k, v in summary["model_scores"].items()
                },
                "multisine_nrmse_pct": {
                    k: round(100.0 * v["multisine_nrmse_mean"], 2)
                    for k, v in summary["model_scores"].items()
                },
                "sinesweep_nrmse_pct": {
                    k: round(100.0 * v["sinesweep_nrmse_mean"], 2)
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
