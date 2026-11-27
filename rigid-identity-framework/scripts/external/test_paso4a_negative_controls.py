#!/usr/bin/env python3
"""Mandatory Paso 4A Negative-Control Suite (runs strictly WITHOUT accessing *_test).

Verifies four adversarial/falsification controls before any blind holdout evaluation:
  NC-1 SYNTHETIC_DECOUPLED_CONTROL: truly decoupled 3-channel resonant nonlinear plant
       must yield zero/negative non-factorization advantage (no false positive on H1).
  NC-2 EQUAL_REPLICA_CONTROL: exact duplicate of QICN_BIDIR_LURE on train-only split
       must yield identically R = 0.0 across every block.
  NC-3 INPUT_PERMUTED_SHAM: cross-realization input permutation on train-only split
       must collapse predictive variance_ratio <= 0.10.
  NC-4 TAMPER_DIGEST_CONTROL: 1-byte mutation of a sealed freeze manifest must raise
       a hard ValueError rejection before any model runs.

Portable: contains zero machine-specific paths.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import tempfile
from pathlib import Path

import numpy as np

SCRIPT_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(SCRIPT_DIR))

from paso4a_core import (  # noqa: E402
    estimate_bla_frf,
    exact_paired_sign_flip,
    fd_subspace_realize,
    fit_qicn_lure_feedback,
    rollout_qicn_lure_closed_loop,
    sha256_file,
    verify_freeze_manifest,
)


def nc1_synthetic_decoupled_control() -> dict:
    """NC-1: Truly decoupled 3-channel resonant oscillators with per-channel softening.

    The coupled QICN model must NOT claim false non-factorization over the factorized
    diagonal model (mean_delta <= +0.005 NRMSE and sign-flip p > 0.05).
    """
    rng = np.random.default_rng(20261127)
    N = 2048
    C = 3
    exc_bins = np.arange(1, 512)
    w_exc = 2.0 * np.pi * exc_bins / N
    n_init = 50

    # Three completely decoupled 2nd-order lightly damped resonators + per-channel softening
    omegas = [0.22, 0.37, 0.54]
    rhos = [0.96, 0.95, 0.97]
    nl_gains = [0.06, 0.05, 0.07]

    def make_multisine(amp: float) -> np.ndarray:
        U = np.zeros((N // 2 + 1, C), dtype=np.complex128)
        phases = rng.uniform(0.0, 2.0 * np.pi, size=(len(exc_bins), C))
        U[exc_bins, :] = np.exp(1j * phases)
        u = np.fft.irfft(U, n=N, axis=0)
        u = u / np.std(u, axis=0, keepdims=True) * amp
        return u

    def sim_decoupled_plant(u: np.ndarray, noise_std: float = 0.015) -> np.ndarray:
        y = np.zeros((N, C), dtype=np.float64)
        for c in range(C):
            a1 = 2.0 * rhos[c] * np.cos(omegas[c])
            a2 = -(rhos[c] ** 2)
            for t in range(2, N):
                soft = -nl_gains[c] * (y[t - 1, c] ** 3) / (1.0 + y[t - 1, c] ** 2)
                y[t, c] = a1 * y[t - 1, c] + a2 * y[t - 2, c] + 0.15 * (u[t, c] + soft)
        return y + rng.normal(0.0, noise_std, size=(N, C))

    u_tr, y_tr = [], []
    for amp in (0.5, 1.0, 1.5):
        for _ in range(4):
            u = make_multisine(amp)
            u_tr.append(u)
            y_tr.append(sim_decoupled_plant(u))
    U_fit = np.stack(u_tr, axis=1)
    Y_fit = np.stack(y_tr, axis=1)

    u_ev, y_ev = [], []
    for amp in (0.5, 1.0, 1.5):
        for _ in range(3):
            u = make_multisine(amp)
            u_ev.append(u)
            y_ev.append(sim_decoupled_plant(u))
    U_ev = np.stack(u_ev, axis=1)
    Y_ev = np.stack(y_ev, axis=1)

    # Fit coupled QICN_BIDIR_LURE (nx=12) vs truly decoupled diagonal QICN_BIDIR_LURE (nx=4 each -> total 12)
    G_c = estimate_bla_frf(u_tr, y_tr, exc_bins)
    ss_c = fd_subspace_realize(G_c[exc_bins], w_exc, q=20, nx=12)
    lure_c = fit_qicn_lure_feedback(ss_c, U_fit, Y_fit, n_init=n_init, lam_rel=0.01)
    Y_hat_c, st_c = rollout_qicn_lure_closed_loop(ss_c, lure_c, U_ev, Y_ev[:n_init], n_init=n_init)

    Y_hat_d = np.zeros_like(Y_ev)
    st_d = True
    for ch in range(C):
        G_ch = estimate_bla_frf([u[:, [ch]] for u in u_tr], [y[:, [ch]] for y in y_tr], exc_bins)
        ss_ch = fd_subspace_realize(G_ch[exc_bins], w_exc, q=20, nx=4)
        lure_ch = fit_qicn_lure_feedback(
            ss_ch, U_fit[:, :, [ch]], Y_fit[:, :, [ch]], n_init=n_init, lam_rel=0.01
        )
        Yp, st = rollout_qicn_lure_closed_loop(
            ss_ch, lure_ch, U_ev[:, :, [ch]], Y_ev[:n_init, :, [ch]], n_init=n_init
        )
        Y_hat_d[:, :, [ch]] = Yp
        st_d = st_d and st

    deltas = []
    for b in range(U_ev.shape[1]):
        e_c = float(
            np.mean(
                np.sqrt(np.mean((Y_ev[n_init:, b] - Y_hat_c[n_init:, b]) ** 2, axis=0))
                / np.std(Y_ev[n_init:, b], axis=0)
            )
        )
        e_d = float(
            np.mean(
                np.sqrt(np.mean((Y_ev[n_init:, b] - Y_hat_d[n_init:, b]) ** 2, axis=0))
                / np.std(Y_ev[n_init:, b], axis=0)
            )
        )
        deltas.append(e_d - e_c)  # positive only if coupled falsely beats decoupled!
    sf = exact_paired_sign_flip(deltas)
    passed = bool(st_c and st_d and sf["mean_delta"] <= 0.005 and sf["p_value_one_sided"] > 0.05)
    return {
        "control_id": "NC-1_SYNTHETIC_DECOUPLED_CONTROL",
        "pass": passed,
        "coupled_stable": st_c,
        "decoupled_stable": st_d,
        "mean_delta_decoupled_minus_coupled": sf["mean_delta"],
        "p_value_one_sided": sf["p_value_one_sided"],
        "deltas": [float(x) for x in deltas],
    }


def nc2_and_nc3_train_only_controls(data_dir: Path) -> tuple[dict, dict]:
    """NC-2 (EQUAL_REPLICA) and NC-3 (INPUT_PERMUTED_SHAM) strictly on FSM *_train."""
    npz_path = data_dir / "fsm-benchmark-data" / "data" / "combined_data.npz"
    d = np.load(npz_path)
    levels = ("100mV", "200mV", "300mV")
    exc_bins = np.arange(1, 3840)
    w_exc = 2.0 * np.pi * exc_bins / 8192
    n_init = 100

    # STRICTLY *_train ONLY (R=0..2 fit -> R=3..5 val)
    u_fit = [d[f"u_{lv}_train"][:, :, r, p] for lv in levels for r in range(3) for p in range(2)]
    y_fit = [d[f"y_{lv}_train"][:, :, r, p] for lv in levels for r in range(3) for p in range(2)]
    U_fit = np.stack(u_fit, axis=1)
    Y_fit = np.stack(y_fit, axis=1)

    u_val = [d[f"u_{lv}_train"][:, :, r, p] for lv in levels for r in range(3, 6) for p in range(2)]
    y_val = [d[f"y_{lv}_train"][:, :, r, p] for lv in levels for r in range(3, 6) for p in range(2)]
    U_val = np.stack(u_val, axis=1)
    Y_val = np.stack(y_val, axis=1)

    G = estimate_bla_frf(u_fit, y_fit, exc_bins)
    ss = fd_subspace_realize(G[exc_bins], w_exc, q=50, nx=36)
    lure = fit_qicn_lure_feedback(ss, U_fit, Y_fit, n_init=n_init, lam_rel=0.003)

    # NC-2: Equal replica must match identically (max abs diff == 0.0)
    Y_a, st_a = rollout_qicn_lure_closed_loop(ss, lure, U_val, Y_val[:n_init], n_init=n_init)
    Y_b, st_b = rollout_qicn_lure_closed_loop(ss, lure, U_val, Y_val[:n_init], n_init=n_init)
    max_diff = float(np.max(np.abs(Y_a - Y_b)))
    nc2 = {
        "control_id": "NC-2_EQUAL_REPLICA_CONTROL",
        "pass": bool(st_a and st_b and max_diff == 0.0),
        "max_abs_diff_meters": max_diff,
        "scope": "fsm_train_only_R0..2_to_R3..5",
    }

    # NC-3: Permute inputs across realizations (cyclic shift by +2 slots = +1 realization)
    U_perm = np.roll(U_val, shift=2, axis=1)
    Y_sham, st_sham = rollout_qicn_lure_closed_loop(ss, lure, U_perm, Y_val[:n_init], n_init=n_init)
    y_mean = np.mean(Y_fit[n_init:], axis=(0, 1))
    null_mse = float(np.mean((Y_val[n_init:] - y_mean[None, None, :]) ** 2))
    true_vr = float(1.0 - np.mean((Y_val[n_init:] - Y_a[n_init:]) ** 2) / null_mse)
    sham_vr = float(1.0 - np.mean((Y_val[n_init:] - Y_sham[n_init:]) ** 2) / null_mse)
    nc3 = {
        "control_id": "NC-3_INPUT_PERMUTED_SHAM",
        "pass": bool(st_sham and true_vr >= 0.90 and sham_vr <= 0.10),
        "matched_input_variance_ratio": true_vr,
        "permuted_sham_variance_ratio": sham_vr,
        "scope": "fsm_train_only_R0..2_to_R3..5",
    }
    return nc2, nc3


def nc4_tamper_digest_control(freeze_manifest: Path, repo_root: Path, data_dir: Path) -> dict:
    """NC-4: A 1-character digest mutation in a temporary copy of the freeze manifest MUST abort."""
    manifest = json.loads(freeze_manifest.read_text(encoding="utf-8"))
    orig_hash = manifest["files"][0]["sha256"]
    tampered_char = "0" if orig_hash[0] != "0" else "1"
    manifest["files"][0]["sha256"] = tampered_char + orig_hash[1:]
    rejected = False
    error_msg = ""
    with tempfile.TemporaryDirectory() as tmpdir:
        tmp_path = Path(tmpdir) / "TAMPERED_MANIFEST.json"
        tmp_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
        try:
            verify_freeze_manifest(tmp_path, repo_root=repo_root, data_dir=data_dir)
        except ValueError as exc:
            rejected = True
            error_msg = str(exc)
    # Also confirm untampered manifest verifies cleanly
    clean = verify_freeze_manifest(freeze_manifest, repo_root=repo_root, data_dir=data_dir)
    return {
        "control_id": "NC-4_TAMPER_DIGEST_CONTROL",
        "pass": bool(rejected and clean["all_verified"]),
        "tamper_rejected": rejected,
        "rejection_message": error_msg,
        "clean_manifest_verified_files": clean["verified_files"],
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Run mandatory Paso 4A-1 negative controls.")
    parser.add_argument("--data-dir", default=os.environ.get("QICN_EXTERNAL_DATA_DIR", ""))
    parser.add_argument("--freeze-manifest", required=True)
    parser.add_argument("--output", required=True)
    args = parser.parse_args()
    if not args.data_dir:
        raise SystemExit("ERROR: --data-dir or QICN_EXTERNAL_DATA_DIR is required.")

    repo_root = Path(__file__).resolve().parents[3]
    data_dir = Path(args.data_dir)
    manifest_path = Path(args.freeze_manifest)

    nc1 = nc1_synthetic_decoupled_control()
    nc2, nc3 = nc2_and_nc3_train_only_controls(data_dir)
    nc4 = nc4_tamper_digest_control(manifest_path, repo_root=repo_root, data_dir=data_dir)
    all_controls = [nc1, nc2, nc3, nc4]
    all_pass = all(c["pass"] for c in all_controls)

    report = {
        "schema": "qicn.paso4a-negative-controls.v1",
        "campaign_id": "PASO_4A_1_CUBESPEC_FSM_2026-11-27",
        "test_split_accessed": False,
        "external_support_certified": False,
        "all_controls_passed": all_pass,
        "controls_passed": sum(1 for c in all_controls if c["pass"]),
        "controls_total": len(all_controls),
        "controls": all_controls,
    }
    out_path = Path(args.output)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    if not all_pass:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
