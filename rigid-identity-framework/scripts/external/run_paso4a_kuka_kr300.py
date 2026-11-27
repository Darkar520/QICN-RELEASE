#!/usr/bin/env python3
"""Paso 4A-2 External Empirical Campaign Runner: Industrial Robot KUKA KR300 R2500 ultra SE.

Evaluates strictly contractive nested QICN inverse dynamics (convex-projection
Prandtl-Ishlinskii gearbox backlash + strictly contractive leaky memory q = 0.85 < 1
+ nested cross-joint Euler-Lagrange residual coupling) against fair coupled-linear,
MIMO ARX, equal-architecture factorized partitions (BASE|WRIST, EVEN|ODD, DIAGONAL),
equal replica, and null rivals.

Strictly enforces Etapa 0 freeze manifest SHA-256 verification before accessing any
blind holdout trajectory (pairs 18..31 or official u_test/y_test).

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

from mat5_reader import load_mat5  # noqa: E402
from paso4a_core import (  # noqa: E402
    exact_paired_sign_flip,
    fit_arx_mimo,
    rollout_arx_mimo,
    sha256_file,
    verify_freeze_manifest,
)

K_LEN = 606
N_INIT = 20
N_JOINTS = 6

# Frozen Etapa 0 hyperparameters (calibrated strictly on pairs 0..11 -> pairs 12..17)
FROZEN_CONFIG = {
    "k_samples_per_run": K_LEN,
    "n_init": N_INIT,
    "train_pair_count": 18,
    "blind_archive_pair_count": 14,
    "blind_official_test_pair_count": 3,
    "total_blind_independent_blocks": 17,
    "pi_radii_rad": [0.01, 0.04, 0.12, 0.35],
    "leaky_alphas": [0.50, 0.85],
    "contraction_q_certified": 0.85,
    "stage1_m_local": 180,
    "stage1_lam_rel": 1e-3,
    "stage2_m_rbf_total": 300,
    "stage2_sigma_mult": 1.3,
    "stage2_lam_cross": 1e-2,
    "linear_lam_rel": 1e-4,
    "arx_na": 6,
    "arx_nb": 6,
    "arx_lam_rel": 1e-3,
    "alpha_family": 0.05,
    "alpha_splits": {
        "H1a_I_int_vs_BASE_WRIST": 0.015,
        "H1b_I_int_vs_CHAIN_CUTS_MIN": 0.015,
        "H2_nonlinear_vs_linear_coupled": 0.020,
    },
    "partitions": {
        "FACTORIZED_BASE_WRIST": [[0, 1, 2], [3, 4, 5]],
        "FACTORIZED_EVEN_ODD": [[0, 2, 4], [1, 3, 5]],
        "FACTORIZED_DIAGONAL": [[0], [1], [2], [3], [4], [5]],
    },
}


def pi_stop_1d(q_rad: np.ndarray, radii: Sequence[float]) -> np.ndarray:
    T = q_rad.shape[0]
    r = np.asarray(radii, dtype=np.float64)
    out = np.zeros((T, len(radii)), dtype=np.float64)
    s = np.zeros(len(radii), dtype=np.float64)
    dq = np.diff(q_rad)
    for t in range(1, T):
        s = np.clip(s + dq[t - 1], -r, r)
        out[t] = s
    return out


def leaky_filter(X: np.ndarray, alpha: float) -> np.ndarray:
    Z = np.empty_like(X)
    Z[0] = X[0]
    b = 1.0 - alpha
    for t in range(1, X.shape[0]):
        Z[t] = alpha * Z[t - 1] + b * X[t]
    return Z


def single_joint_state(u: np.ndarray, j: int) -> np.ndarray:
    q = np.deg2rad(u[:, j : j + 1])
    dq = np.deg2rad(u[:, j + 6 : j + 7])
    ddq = np.deg2rad(u[:, j + 12 : j + 13])
    pi = pi_stop_1d(q[:, 0], FROZEN_CONFIG["pi_radii_rad"])
    f1 = np.tanh(dq / 0.01)
    f2 = np.tanh(dq / 0.05)
    f3 = np.tanh(dq / 0.25)
    core = np.hstack([q, dq, ddq, np.sin(q), np.cos(q), f1, f2, f3, pi])
    mems = [leaky_filter(core, a) for a in FROZEN_CONFIG["leaky_alphas"]]
    return np.hstack([core, *mems])


def extract_pairs_from_block_tensor(U_blocks: np.ndarray) -> list[tuple[int, int, float]]:
    """Deterministically match identical-trajectory physical repetition pairs (corr > 0.995)."""
    n_runs = U_blocks.shape[0]
    used: set[int] = set()
    pairs: list[tuple[int, int, float]] = []
    for i in range(n_runs):
        if i in used:
            continue
        best_j, best_c = -1, -1.0
        for j in range(i + 1, n_runs):
            if j in used:
                continue
            c = float(np.corrcoef(U_blocks[i, :, :6].ravel(), U_blocks[j, :, :6].ravel())[0, 1])
            if c > best_c:
                best_c, best_j = c, j
        if best_c > 0.995:
            used.add(i)
            used.add(best_j)
            pairs.append((i, best_j, best_c))
    return pairs


def fit_stage1_local(U_fit: Sequence[np.ndarray], Y_fit: Sequence[np.ndarray]) -> list[dict[str, Any]]:
    M_loc = FROZEN_CONFIG["stage1_m_local"]
    lam_loc = FROZEN_CONFIG["stage1_lam_rel"]
    models = []
    for j in range(N_JOINTS):
        Sj_tr = np.vstack([single_joint_state(u, j)[N_INIT:] for u in U_fit])
        mu = Sj_tr.mean(axis=0, keepdims=True)
        sd = Sj_tr.std(axis=0, keepdims=True) + 1e-8
        Sn = (Sj_tr - mu) / sd
        step = max(1, len(Sn) // M_loc)
        ctr = Sn[::step][:M_loc]
        cn = np.sum(ctr**2, axis=1)[None, :]
        s2 = 1.0 * Sn.shape[1]

        def _feat(u: np.ndarray, _j=j, _mu=mu, _sd=sd, _ctr=ctr, _cn=cn, _s2=s2) -> np.ndarray:
            X = (single_joint_state(u, _j) - _mu) / _sd
            d2 = np.maximum(0.0, np.sum(X**2, axis=1, keepdims=True) + _cn - 2.0 * (X @ _ctr.T))
            return np.hstack([np.ones((X.shape[0], 1)), X, np.exp(-d2 / (2.0 * _s2))])

        F_tr = np.vstack([_feat(u)[N_INIT:] for u in U_fit])
        y_tr_j = np.concatenate([y[N_INIT:, j] for y in Y_fit])
        XtX = F_tr.T @ F_tr
        sc = float(np.mean(np.diag(XtX)[1:]))
        reg = (lam_loc * max(sc, 1e-30)) * np.eye(F_tr.shape[1])
        reg[0, 0] = 0.0
        w = np.linalg.solve(XtX + reg, F_tr.T @ y_tr_j)
        models.append({"j": j, "mu": mu, "sd": sd, "ctr": ctr, "cn": cn, "s2": s2, "w": w})
    return models


def predict_stage1(models: Sequence[dict[str, Any]], U_list: Sequence[np.ndarray]) -> list[np.ndarray]:
    preds = []
    for u in U_list:
        yp = np.zeros((u.shape[0], N_JOINTS), dtype=np.float64)
        for m in models:
            X = (single_joint_state(u, m["j"]) - m["mu"]) / m["sd"]
            d2 = np.maximum(
                0.0, np.sum(X**2, axis=1, keepdims=True) + m["cn"] - 2.0 * (X @ m["ctr"].T)
            )
            F = np.hstack([np.ones((X.shape[0], 1)), X, np.exp(-d2 / (2.0 * m["s2"]))])
            yp[:, m["j"]] = F @ m["w"]
        preds.append(yp)
    return preds


def _grp_pose_state(u: np.ndarray, grp: Sequence[int]) -> np.ndarray:
    q = np.deg2rad(u[:, grp])
    dq = np.deg2rad(u[:, [j + 6 for j in grp]])
    ddq = np.deg2rad(u[:, [j + 12 for j in grp]])
    return np.hstack([np.sin(q), np.cos(q), dq, ddq, np.tanh(dq / 0.03)])


def _cross_features(
    u: np.ndarray,
    grp: Sequence[int],
    mu: np.ndarray,
    sd: np.ndarray,
    ctr: np.ndarray,
    cn: np.ndarray,
    s2: float,
) -> np.ndarray:
    q = np.deg2rad(u[:, grp])
    dq = np.deg2rad(u[:, [j + 6 for j in grp]])
    ddq = np.deg2rad(u[:, [j + 12 for j in grp]])
    c_l = len(grp)
    X = (_grp_pose_state(u, grp) - mu) / sd
    d2 = np.maximum(0.0, np.sum(X**2, axis=1, keepdims=True) + cn - 2.0 * (X @ ctr.T))
    cols = [np.ones((u.shape[0], 1)), X, np.exp(-d2 / (2.0 * s2))]
    for a in range(c_l):
        for b in range(a + 1, c_l):
            cols.append(np.sin(q[:, a : a + 1] + q[:, b : b + 1]))
            cols.append(np.cos(q[:, a : a + 1] + q[:, b : b + 1]))
            cols.append(np.sin(q[:, a : a + 1] - q[:, b : b + 1]))
            cols.append(np.cos(q[:, a : a + 1] - q[:, b : b + 1]))
    cols.append((np.sin(q)[:, :, None] * ddq[:, None, :]).reshape(u.shape[0], c_l * c_l))
    cols.append((np.cos(q)[:, :, None] * ddq[:, None, :]).reshape(u.shape[0], c_l * c_l))
    dqn = np.sqrt(np.sum(dq**2, axis=1, keepdims=True) + 1.0)
    cols.append((dq[:, :, None] * dq[:, None, :]).reshape(u.shape[0], c_l * c_l) / dqn)
    return np.hstack(cols)


def fit_stage2_nested(
    U_fit: Sequence[np.ndarray],
    Y_fit: Sequence[np.ndarray],
    Y_stage1_fit: Sequence[np.ndarray],
    groups: Sequence[Sequence[int]],
) -> list[dict[str, Any]]:
    M_rbf = FROZEN_CONFIG["stage2_m_rbf_total"]
    sigma_mult = FROZEN_CONFIG["stage2_sigma_mult"]
    lam_cross = FROZEN_CONFIG["stage2_lam_cross"]
    sub_models = []
    for grp in groups:
        grp_list = list(grp)
        if len(grp_list) <= 1:
            sub_models.append({"grp": grp_list, "skip": True})
            continue
        Sg_tr = np.vstack([_grp_pose_state(u, grp_list)[N_INIT:] for u in U_fit])
        mu = Sg_tr.mean(axis=0, keepdims=True)
        sd = Sg_tr.std(axis=0, keepdims=True) + 1e-8
        Sn = (Sg_tr - mu) / sd
        Mg = max(30, int(round(M_rbf * len(grp_list) / float(N_JOINTS))))
        step = max(1, len(Sn) // Mg)
        ctr = Sn[::step][:Mg]
        cn = np.sum(ctr**2, axis=1)[None, :]
        s2 = (sigma_mult**2) * Sn.shape[1]

        F_tr = np.vstack([_cross_features(u, grp_list, mu, sd, ctr, cn, s2)[N_INIT:] for u in U_fit])
        Res_tr = np.vstack(
            [
                (y[N_INIT:, :][:, grp_list] - y1[N_INIT:, :][:, grp_list])
                for y, y1 in zip(Y_fit, Y_stage1_fit)
            ]
        )
        XtX = F_tr.T @ F_tr
        sc = float(np.mean(np.diag(XtX)[1:]))
        reg = (lam_cross * max(sc, 1e-30)) * np.eye(F_tr.shape[1])
        reg[0, 0] = 0.0
        W = np.linalg.solve(XtX + reg, F_tr.T @ Res_tr)
        sub_models.append(
            {"grp": grp_list, "skip": False, "mu": mu, "sd": sd, "ctr": ctr, "cn": cn, "s2": s2, "W": W}
        )
    return sub_models


def predict_stage2_nested(
    stage1_preds: Sequence[np.ndarray],
    stage2_models: Sequence[dict[str, Any]],
    U_eval: Sequence[np.ndarray],
) -> list[np.ndarray]:
    out = [p.copy() for p in stage1_preds]
    for idx_run, u in enumerate(U_eval):
        for sm in stage2_models:
            if sm["skip"]:
                continue
            grp = sm["grp"]
            F = _cross_features(u, grp, sm["mu"], sm["sd"], sm["ctr"], sm["cn"], sm["s2"])
            out[idx_run][:, grp] += F @ sm["W"]
    return out


def fit_and_predict_linear_coupled(
    U_fit: Sequence[np.ndarray],
    Y_fit: Sequence[np.ndarray],
    U_eval: Sequence[np.ndarray],
) -> tuple[list[np.ndarray], int]:
    def _lin_feat(u: np.ndarray) -> np.ndarray:
        mems = [leaky_filter(u, a) for a in FROZEN_CONFIG["leaky_alphas"]]
        return np.hstack([np.ones((u.shape[0], 1)), u, *mems])

    F_tr = np.vstack([_lin_feat(u)[N_INIT:] for u in U_fit])
    Y_tr = np.vstack([y[N_INIT:] for y in Y_fit])
    XtX = F_tr.T @ F_tr
    sc = float(np.mean(np.diag(XtX)[1:]))
    reg = (FROZEN_CONFIG["linear_lam_rel"] * max(sc, 1e-30)) * np.eye(F_tr.shape[1])
    reg[0, 0] = 0.0
    W = np.linalg.solve(XtX + reg, F_tr.T @ Y_tr)
    return [_lin_feat(u) @ W for u in U_eval], int(W.size)


def score_paired_blocks(
    Y_true_runs: Sequence[np.ndarray],
    Y_pred_runs: Sequence[np.ndarray],
    block_meta: Sequence[dict[str, Any]],
) -> dict[str, Any]:
    """Aggregate each paired repetition (2 runs) into 1 strictly independent trajectory block."""
    per_block = []
    for b_idx, meta in enumerate(block_meta):
        r0, r1 = 2 * b_idx, 2 * b_idx + 1
        rmses_p, nrmses_p, mse_p, var_p = [], [], [], []
        for slot in (r0, r1):
            yt = Y_true_runs[slot][N_INIT:]
            yp = Y_pred_runs[slot][N_INIT:]
            err = yt - yp
            rmse_j = np.sqrt(np.mean(err**2, axis=0))
            std_j = np.std(yt, axis=0)
            rmses_p.append(rmse_j)
            nrmses_p.append(rmse_j / std_j)
            mse_p.append(np.mean(err**2))
            var_p.append(np.mean((yt - np.mean(yt, axis=0)) ** 2))
        rmse_j_mean = np.mean(rmses_p, axis=0)
        nrmse_j_mean = np.mean(nrmses_p, axis=0)
        per_block.append(
            {
                "block_id": meta["block_id"],
                "subset": meta["subset"],
                "rmse_nm_mean": float(np.mean(rmse_j_mean)),
                "rmse_nm_by_joint": [float(v) for v in rmse_j_mean],
                "nrmse_mean": float(np.mean(nrmse_j_mean)),
                "nrmse_by_joint": [float(v) for v in nrmse_j_mean],
                "r2_block": float(1.0 - np.mean(mse_p) / max(np.mean(var_p), 1e-30)),
            }
        )

    def _agg(rows: Sequence[dict[str, Any]]) -> dict[str, Any]:
        return {
            "n_blocks": len(rows),
            "rmse_nm_mean": float(np.mean([r["rmse_nm_mean"] for r in rows])),
            "rmse_nm_by_joint": [
                float(np.mean([r["rmse_nm_by_joint"][j] for r in rows])) for j in range(N_JOINTS)
            ],
            "nrmse_mean": float(np.mean([r["nrmse_mean"] for r in rows])),
            "nrmse_by_joint": [
                float(np.mean([r["nrmse_by_joint"][j] for r in rows])) for j in range(N_JOINTS)
            ],
            "r2_mean": float(np.mean([r["r2_block"] for r in rows])),
        }

    official_rows = [r for r in per_block if r["subset"] == "official_test"]
    archive_rows = [r for r in per_block if r["subset"] == "blind_archive_holdout"]
    return {
        "overall_17_blocks": _agg(per_block),
        "official_test_3_blocks": _agg(official_rows) if official_rows else None,
        "blind_archive_14_blocks": _agg(archive_rows) if archive_rows else None,
        "per_block": per_block,
    }


def run_negative_controls(
    data_dir: Path, freeze_manifest: Path, repo_root: Path, output_path: Path
) -> dict[str, Any]:
    """Run NC-1..NC-4 strictly WITHOUT touching blind holdout pairs (18..31) or *_test."""
    mat_path = data_dir / "kuka-kr300" / "extracted" / "inverse_identification_without_raw_data.mat"
    m = load_mat5(mat_path)
    u_tr = m["u_train"]
    y_tr = m["y_train"]
    n_full = u_tr.shape[1] // K_LEN
    U_b = np.stack([u_tr[:, k * K_LEN : (k + 1) * K_LEN].T for k in range(n_full)], axis=0)
    Y_b = np.stack([y_tr[:, k * K_LEN : (k + 1) * K_LEN].T for k in range(n_full)], axis=0)

    # Strictly design pool indices < 36 ONLY
    design_pairs = [(b + k, b + k + 3) for b in range(0, 36, 6) for k in range(3)]
    fit_runs = [idx for pair in design_pairs[:12] for idx in pair]
    val_runs = [idx for pair in design_pairs[12:18] for idx in pair]
    assert max(fit_runs + val_runs) < 36
    U_fit = [U_b[r] for r in fit_runs]
    Y_fit = [Y_b[r] for r in fit_runs]
    U_val = [U_b[r] for r in val_runs]
    Y_val = [Y_b[r] for r in val_runs]

    # NC-1: Synthetic decoupled 6-DOF robot (independent single-joint gravity+friction+PI)
    rng = np.random.default_rng(20261128)
    Y_dec_fit, Y_dec_val = [], []
    for src, dst in ((U_fit, Y_dec_fit), (U_val, Y_dec_val)):
        for u in src:
            ys = np.zeros((K_LEN, N_JOINTS), dtype=np.float64)
            for j in range(N_JOINTS):
                q = np.deg2rad(u[:, j])
                dq = np.deg2rad(u[:, j + 6])
                ddq = np.deg2rad(u[:, j + 12])
                pi = pi_stop_1d(q, [0.05])[:, 0]
                ys[:, j] = (
                    1.5 * np.sin(q)
                    + 0.8 * ddq
                    + 0.7 * np.tanh(dq / 0.03)
                    + 0.4 * pi
                    + rng.normal(0.0, 0.05, size=K_LEN)
                )
            dst.append(ys)
    s1_d = fit_stage1_local(U_fit, Y_dec_fit)
    s1_d_fit = predict_stage1(s1_d, U_fit)
    s1_d_val = predict_stage1(s1_d, U_val)
    s2_d_full = fit_stage2_nested(U_fit, Y_dec_fit, s1_d_fit, [[0, 1, 2, 3, 4, 5]])
    pred_d_full = predict_stage2_nested(s1_d_val, s2_d_full, U_val)
    deltas_nc1 = []
    for p_idx in range(6):
        r0, r1 = 2 * p_idx, 2 * p_idx + 1
        d_p = []
        for sl in (r0, r1):
            yt = Y_dec_val[sl][N_INIT:]
            e_full = float(np.mean(np.sqrt(np.mean((yt - pred_d_full[sl][N_INIT:]) ** 2, axis=0)) / np.std(yt, axis=0)))
            e_diag = float(np.mean(np.sqrt(np.mean((yt - s1_d_val[sl][N_INIT:]) ** 2, axis=0)) / np.std(yt, axis=0)))
            d_p.append(e_diag - e_full)
        deltas_nc1.append(float(np.mean(d_p)))
    sf_nc1 = exact_paired_sign_flip(deltas_nc1)
    nc1 = {
        "control_id": "NC-1_SYNTHETIC_DECOUPLED_CONTROL",
        "pass": bool(sf_nc1["mean_delta"] <= 0.005 and sf_nc1["p_value_one_sided"] > 0.05),
        "mean_delta_diag_minus_coupled": sf_nc1["mean_delta"],
        "p_value_one_sided": sf_nc1["p_value_one_sided"],
    }

    # NC-2 & NC-3 on real KUKA design pool (0..23 -> 24..35)
    s1 = fit_stage1_local(U_fit, Y_fit)
    s1_fit = predict_stage1(s1, U_fit)
    s1_val = predict_stage1(s1, U_val)
    s2_full = fit_stage2_nested(U_fit, Y_fit, s1_fit, [[0, 1, 2, 3, 4, 5]])
    pred_a = predict_stage2_nested(s1_val, s2_full, U_val)
    pred_b = predict_stage2_nested(s1_val, s2_full, U_val)
    max_diff = max(float(np.max(np.abs(a - b))) for a, b in zip(pred_a, pred_b))
    nc2 = {
        "control_id": "NC-2_EQUAL_REPLICA_CONTROL",
        "pass": bool(max_diff == 0.0),
        "max_abs_diff_nm": max_diff,
        "scope": "kuka_design_pool_only_0..35",
    }

    # Permute inputs across distinct trajectories (shift by +2 slots = +1 unique trajectory)
    U_val_perm = U_val[2:] + U_val[:2]
    s1_perm = predict_stage1(s1, U_val_perm)
    pred_sham = predict_stage2_nested(s1_perm, s2_full, U_val_perm)
    y_mean = np.mean(np.vstack([y[N_INIT:] for y in Y_fit]), axis=0)
    null_mse = float(np.mean([(y[N_INIT:] - y_mean) ** 2 for y in Y_val]))
    true_vr = float(1.0 - np.mean([(y[N_INIT:] - p[N_INIT:]) ** 2 for y, p in zip(Y_val, pred_a)]) / null_mse)
    sham_vr = float(1.0 - np.mean([(y[N_INIT:] - p[N_INIT:]) ** 2 for y, p in zip(Y_val, pred_sham)]) / null_mse)
    nc3 = {
        "control_id": "NC-3_INPUT_PERMUTED_SHAM",
        "pass": bool(true_vr >= 0.70 and sham_vr <= 0.10),
        "matched_input_variance_ratio": true_vr,
        "permuted_sham_variance_ratio": sham_vr,
        "scope": "kuka_design_pool_only_0..35",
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
        "campaign_id": "PASO_4A_2_KUKA_KR300_2026-11-27",
        "blind_holdout_accessed": False,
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

    mat_path = data_dir / "kuka-kr300" / "extracted" / "inverse_identification_without_raw_data.mat"
    m = load_mat5(mat_path)
    u_tr, y_tr = m["u_train"], m["y_train"]
    u_te, y_te = m["u_test"], m["y_test"]

    n_full_tr = u_tr.shape[1] // K_LEN
    U_tr_b = np.stack([u_tr[:, k * K_LEN : (k + 1) * K_LEN].T for k in range(n_full_tr)], axis=0)
    Y_tr_b = np.stack([y_tr[:, k * K_LEN : (k + 1) * K_LEN].T for k in range(n_full_tr)], axis=0)

    n_full_te = u_te.shape[1] // K_LEN
    U_te_b = np.stack([u_te[:, k * K_LEN : (k + 1) * K_LEN].T for k in range(n_full_te)], axis=0)
    Y_te_b = np.stack([y_te[:, k * K_LEN : (k + 1) * K_LEN].T for k in range(n_full_te)], axis=0)

    tr_pairs = extract_pairs_from_block_tensor(U_tr_b)
    te_pairs = extract_pairs_from_block_tensor(U_te_b)
    assert len(tr_pairs) == 32, f"Expected 32 paired train trajectories, got {len(tr_pairs)}"
    assert len(te_pairs) == 3, f"Expected 3 paired official test trajectories, got {len(te_pairs)}"

    # Training set: first 18 paired trajectories (36 physical runs)
    fit_pairs = tr_pairs[:18]
    blind_arch_pairs = tr_pairs[18:]  # 14 unseen paired trajectories (28 physical runs)

    # Empirical physical repeatability noise strictly from the 18 training pairs!
    diffs = []
    for a, b, _ in fit_pairs:
        dy = (Y_tr_b[a, N_INIT:] - Y_tr_b[b, N_INIT:]) / np.sqrt(2.0)
        diffs.append(np.sqrt(np.mean(dy**2, axis=0)))
    noise_nm = np.mean(diffs, axis=0)
    fit_runs_all = [idx for a, b, _ in fit_pairs for idx in (a, b)]
    sig_nm = np.std(np.vstack([Y_tr_b[r, N_INIT:] for r in fit_runs_all]), axis=0)
    noise_nrmse = noise_nm / sig_nm
    noise_floor = {
        "source": "train_18_pairs_physical_repeatability",
        "noise_rms_nm_by_joint": [float(v) for v in noise_nm],
        "signal_std_nm_by_joint": [float(v) for v in sig_nm],
        "noise_nrmse_by_joint": [float(v) for v in noise_nrmse],
        "mean_nrmse_floor": float(np.mean(noise_nrmse)),
    }

    U_fit = [U_tr_b[r] for r in fit_runs_all]
    Y_fit = [Y_tr_b[r] for r in fit_runs_all]

    # Assemble the n=17 strictly blind independent paired trajectory blocks (34 physical runs)
    U_eval, Y_eval, block_meta = [], [], []
    for idx_p, (a, b, corr) in enumerate(blind_arch_pairs):
        block_meta.append(
            {
                "block_id": f"ARCHIVE_PAIR_{idx_p+1:02d}_R{a}_{b}",
                "subset": "blind_archive_holdout",
                "rep_position_corr": float(corr),
            }
        )
        U_eval.extend([U_tr_b[a], U_tr_b[b]])
        Y_eval.extend([Y_tr_b[a], Y_tr_b[b]])
    for idx_p, (a, b, corr) in enumerate(te_pairs):
        block_meta.append(
            {
                "block_id": f"OFFICIAL_TEST_PAIR_{idx_p+1:02d}_R{a}_{b}",
                "subset": "official_test",
                "rep_position_corr": float(corr),
            }
        )
        U_eval.extend([U_te_b[a], U_te_b[b]])
        Y_eval.extend([Y_te_b[a], Y_te_b[b]])

    # Fit ALL frozen models strictly on U_fit, Y_fit
    s1 = fit_stage1_local(U_fit, Y_fit)
    s1_fit = predict_stage1(s1, U_fit)
    s1_eval = predict_stage1(s1, U_eval)

    s2_full = fit_stage2_nested(U_fit, Y_fit, s1_fit, [[0, 1, 2, 3, 4, 5]])
    s2_bw = fit_stage2_nested(U_fit, Y_fit, s1_fit, FROZEN_CONFIG["partitions"]["FACTORIZED_BASE_WRIST"])
    s2_eo = fit_stage2_nested(U_fit, Y_fit, s1_fit, FROZEN_CONFIG["partitions"]["FACTORIZED_EVEN_ODD"])

    arx_model = fit_arx_mimo(
        U_fit,
        Y_fit,
        na=FROZEN_CONFIG["arx_na"],
        nb=FROZEN_CONFIG["arx_nb"],
        t_start=N_INIT,
        lam_rel=FROZEN_CONFIG["arx_lam_rel"],
    )

    predictions: dict[str, list[np.ndarray]] = {}
    predictions["QICN_NESTED_COUPLED"] = predict_stage2_nested(s1_eval, s2_full, U_eval)
    predictions["EQUAL_REPLICA"] = predict_stage2_nested(s1_eval, s2_full, U_eval)
    predictions["FACTORIZED_BASE_WRIST"] = predict_stage2_nested(s1_eval, s2_bw, U_eval)
    predictions["FACTORIZED_EVEN_ODD"] = predict_stage2_nested(s1_eval, s2_eo, U_eval)
    predictions["FACTORIZED_DIAGONAL"] = [p.copy() for p in s1_eval]

    lin_preds, lin_n_params = fit_and_predict_linear_coupled(U_fit, Y_fit, U_eval)
    predictions["RIVAL_LINEAR_COUPLED"] = lin_preds

    predictions["RIVAL_ARX_MIMO"] = [
        rollout_arx_mimo(arx_model, u, y[:N_INIT], n_init=N_INIT) for u, y in zip(U_eval, Y_eval)
    ]

    y_mean = np.mean(np.vstack([y[N_INIT:] for y in Y_fit]), axis=0)
    predictions["NULL_MEAN"] = [np.broadcast_to(y_mean[None, :], y.shape).copy() for y in Y_eval]

    stability = {
        name: bool(all(np.all(np.isfinite(p)) for p in plist))
        for name, plist in predictions.items()
    }
    model_scores = {
        name: score_paired_blocks(Y_eval, plist, block_meta)
        for name, plist in predictions.items()
    }

    null_mse = float(np.mean([(y[N_INIT:] - p[N_INIT:]) ** 2 for y, p in zip(Y_eval, predictions["NULL_MEAN"])]))
    variance_ratios = {
        name: float(
            1.0 - np.mean([(y[N_INIT:] - p[N_INIT:]) ** 2 for y, p in zip(Y_eval, plist)]) / max(null_mse, 1e-30)
        )
        for name, plist in predictions.items()
    }

    # Preregistered paired contrasts across n=17 independent trajectories
    q_n = [r["nrmse_mean"] for r in model_scores["QICN_NESTED_COUPLED"]["per_block"]]
    rep_n = [r["nrmse_mean"] for r in model_scores["EQUAL_REPLICA"]["per_block"]]
    bw_n = [r["nrmse_mean"] for r in model_scores["FACTORIZED_BASE_WRIST"]["per_block"]]
    eo_n = [r["nrmse_mean"] for r in model_scores["FACTORIZED_EVEN_ODD"]["per_block"]]
    dg_n = [r["nrmse_mean"] for r in model_scores["FACTORIZED_DIAGONAL"]["per_block"]]
    lin_n = [r["nrmse_mean"] for r in model_scores["RIVAL_LINEAR_COUPLED"]["per_block"]]
    arx_n = [r["nrmse_mean"] for r in model_scores["RIVAL_ARX_MIMO"]["per_block"]]
    chain_min_n = [min(e, d) for e, d in zip(eo_n, dg_n)]

    deltas_map = {
        "H1a_I_int_vs_BASE_WRIST": [b - q for b, q in zip(bw_n, q_n)],
        "H1b_I_int_vs_CHAIN_CUTS_MIN": [c - q for c, q in zip(chain_min_n, q_n)],
        "H2_nonlinear_vs_linear_coupled": [l - q for l, q in zip(lin_n, q_n)],
    }
    diag_deltas = {
        "DIAG_vs_ARX_MIMO": [a - q for a, q in zip(arx_n, q_n)],
        "DIAG_vs_DIAGONAL": [d - q for d, q in zip(dg_n, q_n)],
        "DIAG_JOINT4_BASE_WRIST": [
            model_scores["FACTORIZED_BASE_WRIST"]["per_block"][i]["nrmse_by_joint"][4]
            - model_scores["QICN_NESTED_COUPLED"]["per_block"][i]["nrmse_by_joint"][4]
            for i in range(len(block_meta))
        ],
        "CONTROL_EQUAL_REPLICA": [r - q for r, q in zip(rep_n, q_n)],
    }

    sf_primary = {cid: exact_paired_sign_flip(vals) for cid, vals in deltas_map.items()}
    sf_diag = {cid: exact_paired_sign_flip(vals) for cid, vals in diag_deltas.items()}

    output_dir.mkdir(parents=True, exist_ok=True)
    node_in = {
        "campaign_id": "PASO_4A_2_KUKA_KR300_2026-11-27",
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
    node_in_path = output_dir / "INFERENCE_NODE_INPUT_4A_2.json"
    node_out_path = output_dir / "INFERENCE_NODE_4A_2.json"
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
        "campaign_id": "PASO_4A_2_KUKA_KR300_2026-11-27",
        "benchmark": {
            "name": "KUKA KR300 R2500 ultra SE Industrial Robot (Inverse Dynamics)",
            "source_url": "https://fdm-fallback.uni-kl.de/TUK/FB/MV/WSKL/0001/Robot_Identification_Benchmark_Without_Raw_Data.rar",
            "archive_rel": "kuka-kr300/extracted/inverse_identification_without_raw_data.mat",
            "archive_sha256": sha256_file(mat_path),
            "fs_hz": 10.0,
            "k_samples_per_run": K_LEN,
            "n_init": N_INIT,
            "train_pairs": len(fit_pairs),
            "blind_holdout_independent_blocks": len(block_meta),
            "blind_archive_blocks": len(blind_arch_pairs),
            "official_test_blocks": len(te_pairs),
            "forward_dynamics_note": "Open-loop forward torque->angle dynamics is a non-contractive double integrator (|z|=1, outside BaseCore q<1 scope; deferred to v2.0).",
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
            "QICN_NESTED_COUPLED": {
                "leaky_alphas": FROZEN_CONFIG["leaky_alphas"],
                "strictly_contractive": True,
                "q_certified": FROZEN_CONFIG["contraction_q_certified"],
                "pi_projection_lipschitz": 1.0,
            },
            "RIVAL_LINEAR_COUPLED": {
                "q_certified": FROZEN_CONFIG["contraction_q_certified"],
                "n_params": lin_n_params,
            },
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
                    {"block_id": block_meta[i]["block_id"], "delta_nrmse": float(deltas_map[cid][i])}
                    for i in range(len(block_meta))
                ],
                "sign_flip": sf_primary[cid],
                "node_inference": node_inf["contrasts"][cid],
            }
            for cid in deltas_map
        },
        "diagnostic_contrasts_nrmse": {
            cid: {
                "deltas_by_block": [
                    {"block_id": block_meta[i]["block_id"], "delta_nrmse": float(diag_deltas[cid][i])}
                    for i in range(len(block_meta))
                ],
                "sign_flip": sf_diag[cid],
            }
            for cid in diag_deltas
        },
        "runtime_seconds": round(time.time() - t0, 3),
        "node_bridge_stderr": proc.stderr.strip(),
    }

    (output_dir / "RESULTADOS_4A_2_KUKA_KR300.json").write_text(
        json.dumps(summary, indent=2) + "\n", encoding="utf-8"
    )
    return summary


def main() -> None:
    parser = argparse.ArgumentParser(description="Paso 4A-2 KUKA KR300 runner.")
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
            output_path=out_dir / "NEGATIVE_CONTROLS_4A_2.json",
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
                "overall_17_nrmse_pct": {
                    k: round(100.0 * v["overall_17_blocks"]["nrmse_mean"], 2)
                    for k, v in summary["model_scores"].items()
                },
                "official_3_nrmse_pct": {
                    k: round(100.0 * v["official_test_3_blocks"]["nrmse_mean"], 2)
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
