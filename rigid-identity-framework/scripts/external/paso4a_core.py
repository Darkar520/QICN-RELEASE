#!/usr/bin/env python3
"""Reusable Paso 4A external-benchmark dynamical core (pure NumPy + stdlib).

Implements QICN BaseCore / Paper IX contractive state-space + closed-loop
bidirectional Lur'e feedback with 1-Lipschitz convex-projection Prandtl-Ishlinskii
stop operators, fair linear/ARX/factorized rivals, discrete Lyapunov contraction
certification, exact paired sign-flip inference, and SHA-256 freeze verification.

Portable: contains zero machine-specific paths. All external data directories
are supplied via CLI arguments or QICN_EXTERNAL_DATA_DIR.
"""

from __future__ import annotations

import hashlib
import json
import math
from pathlib import Path
from typing import Any, Sequence

import numpy as np


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def verify_freeze_manifest(manifest_path: Path, repo_root: Path, data_dir: Path) -> dict[str, Any]:
    """Verify every SHA-256 entry in a Paso 4A freeze manifest before blind scoring."""
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    if manifest.get("schema") != "qicn.paso4a-freeze-manifest.v1":
        raise ValueError(f"Unexpected freeze manifest schema: {manifest.get('schema')}")
    checks = []
    for entry in manifest.get("files", []):
        scope = entry["scope"]
        rel = entry["path"]
        expected = entry["sha256"].lower()
        target = (data_dir / rel) if scope == "external_data" else (repo_root / rel)
        if not target.is_file():
            raise FileNotFoundError(f"Freeze manifest target missing: {scope}:{rel}")
        actual = sha256_file(target).lower()
        if actual != expected:
            raise ValueError(
                f"SHA-256 tamper/mismatch on {scope}:{rel}: expected={expected} actual={actual}"
            )
        checks.append({"scope": scope, "path": rel, "sha256": actual, "match": True})
    return {
        "campaign_id": manifest["campaign_id"],
        "manifest_sha256": sha256_file(manifest_path),
        "verified_files": len(checks),
        "checks": checks,
        "all_verified": True,
    }


def compute_lyapunov_contraction(A: np.ndarray, max_doublings: int = 30) -> dict[str, Any]:
    """Certify strict discrete-time contraction in a quadratic Lyapunov metric P.

    Solves A^T P A - P = -I by Smith doubling (exact for rho(A) < 1) and returns:
      - rho: spectral radius max |lambda_i(A)|
      - q_lyapunov: exact induced 2-norm ||P^{1/2} A P^{-1/2}||_2 < 1
      - residual_rel: ||A^T P A - P + I||_F / ||P||_F
    """
    A = np.asarray(A, dtype=np.float64)
    nx = A.shape[0]
    eigs = np.linalg.eigvals(A)
    rho = float(np.max(np.abs(eigs))) if nx > 0 else 0.0
    if rho >= 1.0:
        return {
            "nx": nx,
            "rho": rho,
            "strictly_contractive": False,
            "q_lyapunov": None,
            "lyapunov_residual_rel": None,
        }
    Ak = A.copy()
    Pk = np.eye(nx, dtype=np.float64)
    for _ in range(max_doublings):
        P_next = Pk + Ak.T @ Pk @ Ak
        A_next = Ak @ Ak
        diff = np.linalg.norm(P_next - Pk, ord="fro")
        Pk, Ak = P_next, A_next
        if diff <= 1e-12 * max(1.0, np.linalg.norm(Pk, ord="fro")):
            break
    Pk = 0.5 * (Pk + Pk.T)
    res_mat = A.T @ Pk @ A - Pk + np.eye(nx)
    res_rel = float(np.linalg.norm(res_mat, ord="fro") / max(1.0, np.linalg.norm(Pk, ord="fro")))
    evals, evecs = np.linalg.eigh(Pk)
    min_eval = float(np.min(evals))
    if min_eval <= 0.0:
        return {
            "nx": nx,
            "rho": rho,
            "strictly_contractive": False,
            "q_lyapunov": None,
            "lyapunov_residual_rel": res_rel,
        }
    s_half = np.sqrt(evals)
    P_half = (evecs * s_half[None, :]) @ evecs.T
    P_inv_half = (evecs * (1.0 / s_half)[None, :]) @ evecs.T
    A_tilde = P_half @ A @ P_inv_half
    q_lyap = float(np.linalg.norm(A_tilde, ord=2))
    return {
        "nx": nx,
        "rho": rho,
        "strictly_contractive": bool(rho < 1.0 and q_lyap < 1.0),
        "q_lyapunov": q_lyap,
        "lyapunov_cond": float(np.max(evals) / min_eval),
        "lyapunov_residual_rel": res_rel,
    }


def estimate_bla_frf(
    u_list: Sequence[np.ndarray],
    y_list: Sequence[np.ndarray],
    exc_bins: np.ndarray,
    weights: Sequence[float] | None = None,
    reg: float = 1e-12,
) -> np.ndarray:
    """Estimate nonparametric Best Linear Approximation FRF G(jw) on excited FFT bins."""
    n_samples = u_list[0].shape[0]
    c_in = u_list[0].shape[1]
    c_out = y_list[0].shape[1]
    n_rfft = n_samples // 2 + 1
    if weights is None:
        weights = [1.0] * len(u_list)
    Uf = np.stack([np.fft.rfft(u * w, axis=0) for u, w in zip(u_list, weights)], axis=2)
    Yf = np.stack([np.fft.rfft(y * w, axis=0) for y, w in zip(y_list, weights)], axis=2)
    G = np.zeros((n_rfft, c_out, c_in), dtype=np.complex128)
    eye_in = reg * np.eye(c_in, dtype=np.complex128)
    for k in exc_bins:
        Uk = Uf[k]
        Yk = Yf[k]
        G[k] = Yk @ Uk.conj().T @ np.linalg.inv(Uk @ Uk.conj().T + eye_in)
    return G


def fd_subspace_realize(
    G_freq: np.ndarray,
    freqs_rad: np.ndarray,
    q: int,
    nx: int,
    max_rho: float = 0.9995,
) -> dict[str, Any]:
    """McKelvey-Akcay-Ljung (1996) Frequency-Domain Subspace Realization (pure NumPy)."""
    M, p, m_in = G_freq.shape
    z = np.exp(1j * freqs_rad)
    Zpow = z[None, :] ** np.arange(q)[:, None]
    G_blk = np.einsum("rm,mpi->rpmi", Zpow, G_freq).reshape(q * p, M * m_in)
    U_blk = np.einsum("rm,ij->rimj", Zpow, np.eye(m_in)).reshape(q * m_in, M * m_in)
    G_re = np.hstack([G_blk.real, G_blk.imag])
    U_re = np.hstack([U_blk.real, U_blk.imag])
    UUt = U_re @ U_re.T
    G_perp = G_re - (G_re @ U_re.T) @ np.linalg.solve(UUt + 1e-12 * np.eye(q * m_in), U_re)
    U_svd, s_svd, _ = np.linalg.svd(G_perp, full_matrices=False)
    nx_eff = min(nx, U_svd.shape[1], (q - 1) * p)
    Obs = U_svd[:, :nx_eff]
    Cm = Obs[:p, :]
    A, _, _, _ = np.linalg.lstsq(Obs[:-p, :], Obs[p:, :], rcond=None)
    rho_raw = float(np.max(np.abs(np.linalg.eigvals(A))))
    stabilized = False
    if rho_raw >= max_rho:
        A = A * ((max_rho - 0.0003) / rho_raw)
        stabilized = True
    I_nx = np.eye(nx_eff, dtype=np.complex128)
    Z_mat = z[:, None, None] * I_nx[None, :, :] - A[None, :, :]
    C_rhs = np.broadcast_to(Cm.T[None, :, :], (M, nx_eff, p)).astype(np.complex128)
    X_res = np.linalg.solve(Z_mat.transpose(0, 2, 1), C_rhs).transpose(0, 2, 1)
    Phi_c = np.zeros((M, p, nx_eff + p), dtype=np.complex128)
    Phi_c[:, :, :nx_eff] = X_res
    for i in range(p):
        Phi_c[:, i, nx_eff + i] = 1.0
    Phi_c = Phi_c.reshape(M * p, nx_eff + p)
    Y_c = G_freq.reshape(M * p, m_in)
    BD, _, _, _ = np.linalg.lstsq(
        np.vstack([Phi_c.real, Phi_c.imag]),
        np.vstack([Y_c.real, Y_c.imag]),
        rcond=None,
    )
    B = BD[:nx_eff, :]
    D = BD[nx_eff:, :]
    cert = compute_lyapunov_contraction(A)
    return {
        "A": A,
        "B": B,
        "C": Cm,
        "D": D,
        "rho_raw": rho_raw,
        "stabilized": stabilized,
        "contraction": cert,
        "top_singular_values": [float(v) for v in s_svd[: min(nx_eff + 4, len(s_svd))]],
    }


def sim_ss_batch(
    A: np.ndarray,
    B: np.ndarray,
    Cm: np.ndarray,
    D: np.ndarray,
    U_batch: np.ndarray,
    X0: np.ndarray | None = None,
) -> np.ndarray:
    """Vectorized causal discrete-time state-space rollout. U_batch: (T, Batch, c_in)."""
    T, Batch, _ = U_batch.shape
    nx = A.shape[0]
    X = np.zeros((Batch, nx), dtype=np.float64) if X0 is None else X0.copy()
    Y = np.empty((T, Batch, Cm.shape[0]), dtype=np.float64)
    At, Bt, Ct, Dt = A.T, B.T, Cm.T, D.T
    BU = U_batch @ Bt
    DU = U_batch @ Dt
    for t in range(T):
        Y[t] = X @ Ct + DU[t]
        X = X @ At + BU[t]
    return Y


def fit_x0_batch(
    A: np.ndarray,
    B: np.ndarray,
    Cm: np.ndarray,
    D: np.ndarray,
    U_init: np.ndarray,
    Y_init: np.ndarray,
    lam: float = 1e-10,
) -> np.ndarray:
    """Estimate initial state x0 strictly from the permitted [0:n_init] window."""
    n_init, Batch, c_out = Y_init.shape
    nx = A.shape[0]
    Y_zero = sim_ss_batch(A, B, Cm, D, U_init, X0=None)
    res = (Y_init - Y_zero).transpose(0, 2, 1).reshape(n_init * c_out, Batch)
    O = np.zeros((n_init * c_out, nx), dtype=np.float64)
    M = Cm.copy()
    for t in range(n_init):
        O[t * c_out : (t + 1) * c_out, :] = M
        M = M @ A
    X0 = np.linalg.solve(O.T @ O + lam * np.eye(nx), O.T @ res)
    return X0.T


def lure_feedback_features_seq(
    Y_arr: np.ndarray,
    y_scale: float,
    radii_y: Sequence[float],
    gamma_env: float,
    env_clip: float = 9.0,
) -> np.ndarray:
    """Compute strictly causal closed-loop Lur'e features on output trajectory Y_arr (T, B, C).

    Combines:
      - normalized displacement yn and velocity dyn
      - contractive causal vibration-energy envelope e_t in [0, env_clip]
        driving bounded viscoelastic softening stiffness and nonlinear damping
      - instantaneous bounded Duffing softening
      - exact 1-Lipschitz convex-projection Prandtl-Ishlinskii stop operators P_{[-r_k, r_k]}
    """
    T, Batch, c_dim = Y_arr.shape
    yn = Y_arr / y_scale
    dyn = np.zeros_like(yn)
    dyn[1:] = yn[1:] - yn[:-1]
    K = len(radii_y)
    pi_out = np.zeros((T, Batch, c_dim, K), dtype=np.float64)
    env_out = np.zeros((T, Batch, 1), dtype=np.float64)
    s = np.zeros((Batch, c_dim, K), dtype=np.float64)
    e = np.mean(yn[0] ** 2, axis=1, keepdims=True)
    rr = np.asarray(radii_y, dtype=np.float64)[None, None, :]
    for t in range(T):
        if t > 0:
            s = np.clip(s + dyn[t][:, :, None], -rr, rr)
            pi_out[t] = s
        e = (1.0 - gamma_env) * e + gamma_env * np.mean(yn[t] ** 2, axis=1, keepdims=True)
        env_out[t] = np.clip(e, 0.0, env_clip)
    e_rms = np.sqrt(env_out + 1e-4)
    sat_e = e_rms / (1.0 + e_rms / 3.0)
    r1 = np.sqrt(np.mean(yn**2, axis=2, keepdims=True) + 1e-6)
    sat_r1 = r1 / (1.0 + r1 / 3.0)
    feats = [
        yn,
        dyn,
        yn * sat_e,
        dyn * sat_e,
        yn * (sat_e**2),
        yn * sat_r1,
        pi_out.reshape(T, Batch, c_dim * K),
    ]
    return np.concatenate(feats, axis=2)


def fit_qicn_lure_feedback(
    ss_model: dict[str, Any],
    U_fit: np.ndarray,
    Y_fit: np.ndarray,
    n_init: int,
    radii_y: Sequence[float] = (0.15, 0.45, 1.0, 2.0),
    gamma_env: float = 0.02,
    lam_rel: float = 0.003,
    env_clip: float = 9.0,
) -> dict[str, Any]:
    """Fit closed-loop bidirectional Lur'e feedback gain K_fb by convex ridge regression."""
    A, B, Cm, D = ss_model["A"], ss_model["B"], ss_model["C"], ss_model["D"]
    T, Batch, c_in = U_fit.shape
    c_out = Y_fit.shape[2]
    y_scale = float(np.std(Y_fit))
    if y_scale <= 0.0:
        y_scale = 1.0
    Phi_raw = np.zeros((T, Batch, c_out * (6 + len(radii_y))), dtype=np.float64)
    Phi_raw[1:] = lure_feedback_features_seq(
        Y_fit[:-1], y_scale=y_scale, radii_y=radii_y, gamma_env=gamma_env, env_clip=env_clip
    )
    F_dim = Phi_raw.shape[2]
    X0_fit = fit_x0_batch(A, B, Cm, D, U_fit[:n_init], Y_fit[:n_init])
    Y_lin_fit = sim_ss_batch(A, B, Cm, D, U_fit, X0_fit)
    Res_fit = (Y_fit[n_init:] - Y_lin_fit[n_init:]).reshape(-1)

    Phi_G_cols = []
    for c in range(c_in):
        Ub = np.zeros((T, Batch, F_dim, c_in), dtype=np.float64)
        Ub[:, :, :, c] = Phi_raw
        Yb = sim_ss_batch(A, B, Cm, D, Ub.reshape(T, Batch * F_dim, c_in), X0=None)
        Phi_G_cols.append(
            Yb[n_init:]
            .reshape(T - n_init, Batch, F_dim, c_out)
            .transpose(0, 1, 3, 2)
            .reshape(-1, F_dim)
        )
    Phi_G = np.hstack(Phi_G_cols)
    G_gram = Phi_G.T @ Phi_G
    gram_scale = float(np.mean(np.diag(G_gram)))
    reg = (lam_rel * max(gram_scale, 1e-30)) * np.eye(c_in * F_dim)
    w_fb = np.linalg.solve(G_gram + reg, Phi_G.T @ Res_fit)
    K_fb = w_fb.reshape(c_in, F_dim).T  # (F_dim, c_in)
    return {
        "K_fb": K_fb,
        "y_scale": y_scale,
        "radii_y": list(radii_y),
        "gamma_env": float(gamma_env),
        "env_clip": float(env_clip),
        "lam_rel": float(lam_rel),
        "n_params_fb": int(K_fb.size),
        "gram_diag_scale": gram_scale,
        "k_fb_frobenius_norm": float(np.linalg.norm(K_fb, ord="fro")),
    }


def rollout_qicn_lure_closed_loop(
    ss_model: dict[str, Any],
    lure_params: dict[str, Any],
    U_eval: np.ndarray,
    Y_init: np.ndarray,
    n_init: int,
    divergence_limit: float = 1e3,
) -> tuple[np.ndarray, bool]:
    """Purely causal free-running closed-loop rollout using ONLY Y_init[:n_init]."""
    A, B, Cm, D = ss_model["A"], ss_model["B"], ss_model["C"], ss_model["D"]
    K_fb = lure_params["K_fb"]
    y_scale = lure_params["y_scale"]
    radii_y = lure_params["radii_y"]
    gamma_env = lure_params["gamma_env"]
    env_clip = lure_params["env_clip"]

    T, Batch, c_in = U_eval.shape
    c_out = Y_init.shape[2]
    F_dim = K_fb.shape[0]

    Phi_init = np.zeros((n_init, Batch, F_dim), dtype=np.float64)
    Phi_init[1:] = lure_feedback_features_seq(
        Y_init[: n_init - 1], y_scale=y_scale, radii_y=radii_y, gamma_env=gamma_env, env_clip=env_clip
    )
    U_init_tot = U_eval[:n_init] + Phi_init @ K_fb
    X = fit_x0_batch(A, B, Cm, D, U_init_tot, Y_init[:n_init])

    Y_out = np.zeros((T, Batch, c_out), dtype=np.float64)
    At, Bt, Ct, Dt = A.T, B.T, Cm.T, D.T
    s_pi = np.zeros((Batch, c_out, len(radii_y)), dtype=np.float64)
    rr = np.asarray(radii_y, dtype=np.float64)[None, None, :]
    e_env = np.mean((Y_init[0] / y_scale) ** 2, axis=1, keepdims=True)
    y_prev2 = Y_init[0].copy()
    stable = True
    limit_abs = divergence_limit * max(y_scale, 1e-12)

    for t in range(T):
        if t == 0:
            u_fb = np.zeros((Batch, c_in), dtype=np.float64)
        else:
            y_src = Y_init[t - 1] if t <= n_init else Y_out[t - 1]
            yn = y_src / y_scale
            dyn = (y_src - y_prev2) / y_scale if t >= 2 else np.zeros_like(yn)
            s_pi = np.clip(s_pi + dyn[:, :, None], -rr, rr)
            e_env = np.clip(
                (1.0 - gamma_env) * e_env + gamma_env * np.mean(yn**2, axis=1, keepdims=True),
                0.0,
                env_clip,
            )
            e_rms = np.sqrt(e_env + 1e-4)
            sat_e = e_rms / (1.0 + e_rms / 3.0)
            r1 = np.sqrt(np.mean(yn**2, axis=1, keepdims=True) + 1e-6)
            sat_r1 = r1 / (1.0 + r1 / 3.0)
            feat = np.concatenate(
                [
                    yn,
                    dyn,
                    yn * sat_e,
                    dyn * sat_e,
                    yn * (sat_e**2),
                    yn * sat_r1,
                    s_pi.reshape(Batch, c_out * len(radii_y)),
                ],
                axis=1,
            )
            u_fb = feat @ K_fb
            y_prev2 = y_src
        u_tot = U_eval[t] + u_fb
        y_now = X @ Ct + u_tot @ Dt
        if not np.all(np.isfinite(y_now)) or float(np.max(np.abs(y_now))) > limit_abs:
            stable = False
            Y_out[t:] = np.nan
            break
        Y_out[t] = y_now
        X = X @ At + u_tot @ Bt
    return Y_out, stable


def fit_arx_mimo(
    u_list: Sequence[np.ndarray],
    y_list: Sequence[np.ndarray],
    na: int,
    nb: int,
    t_start: int,
    lam_rel: float = 1e-4,
) -> dict[str, Any]:
    """Standard coupled MIMO ARX baseline with companion-matrix contraction check."""
    c_in = u_list[0].shape[1]
    c_out = y_list[0].shape[1]
    Xs, Ys = [], []
    for u, y in zip(u_list, y_list):
        T = y.shape[0]
        cols = [np.ones((T - t_start, 1), dtype=np.float64)]
        for k in range(1, na + 1):
            cols.append(y[t_start - k : T - k])
        for j in range(0, nb + 1):
            cols.append(u[t_start - j : T - j])
        Xs.append(np.hstack(cols))
        Ys.append(y[t_start:T])
    X = np.vstack(Xs)
    Y = np.vstack(Ys)
    XtX = X.T @ X
    scale = float(np.mean(np.diag(XtX)[1:])) if X.shape[1] > 1 else 1.0
    reg = (lam_rel * max(scale, 1e-30)) * np.eye(X.shape[1])
    reg[0, 0] = 0.0
    W = np.linalg.solve(XtX + reg, X.T @ Y)
    M = np.zeros((na * c_out, na * c_out), dtype=np.float64)
    for k in range(na):
        M[0:c_out, k * c_out : (k + 1) * c_out] = W[1 + k * c_out : 1 + (k + 1) * c_out, :].T
    if na > 1:
        M[c_out:, :-c_out] = np.eye((na - 1) * c_out)
    rho = float(np.max(np.abs(np.linalg.eigvals(M)))) if na > 0 else 0.0
    return {
        "W": W,
        "na": na,
        "nb": nb,
        "c_in": c_in,
        "c_out": c_out,
        "rho": rho,
        "strictly_stable": bool(rho < 1.0),
        "n_params": int(W.size),
    }


def rollout_arx_mimo(
    model: dict[str, Any],
    u: np.ndarray,
    y_init: np.ndarray,
    n_init: int,
) -> np.ndarray:
    """Free-running causal MIMO ARX rollout from y_init[:n_init]."""
    W, na, nb, c_in, c_out = model["W"], model["na"], model["nb"], model["c_in"], model["c_out"]
    T = u.shape[0]
    y_hat = np.zeros((T, c_out), dtype=np.float64)
    y_hat[:n_init] = y_init[:n_init]
    exog = np.broadcast_to(W[0:1, :], (T, c_out)).copy()
    offset = 1 + na * c_out
    for j in range(0, nb + 1):
        exog[n_init:] += u[n_init - j : T - j] @ W[offset + j * c_in : offset + (j + 1) * c_in, :]
    A_rev = W[1 : 1 + na * c_out, :].reshape(na, c_out, c_out)[::-1].reshape(na * c_out, c_out)
    for t in range(n_init, T):
        y_hat[t] = exog[t] + y_hat[t - na : t].reshape(-1) @ A_rev
    return y_hat


def exact_paired_sign_flip(deltas: Sequence[float], max_exact_n: int = 18, seed: int = 20261127) -> dict[str, Any]:
    """One-sided paired sign-flip randomization test for H0: E[delta] = 0 vs H1: E[delta] > 0.

    Exact enumeration over all 2^n sign flips when n <= max_exact_n; deterministic
    Monte Carlo with Phipson-Smyth (k+1)/(B+1) upper bound when n > max_exact_n.
    """
    arr = np.asarray(deltas, dtype=np.float64)
    n = int(arr.size)
    if n < 2:
        raise ValueError("Need at least 2 independent blocks for paired sign-flip inference")
    obs_mean = float(np.mean(arr))
    obs_sum = float(np.sum(arr))
    positive_blocks = int(np.sum(arr > 0.0))
    negative_blocks = int(np.sum(arr < 0.0))
    std_ddof1 = float(np.std(arr, ddof=1)) if n > 1 else 0.0
    cohen_d = float(obs_mean / std_ddof1) if std_ddof1 > 0.0 else (math.inf if obs_mean > 0 else 0.0)
    # Exact Hodges-Lehmann Walsh median of pairwise averages (robust location)
    walsh = [0.5 * (arr[i] + arr[j]) for i in range(n) for j in range(i, n)]
    hl_median = float(np.median(walsh))

    if n <= max_exact_n:
        total = 1 << n
        # Vectorized Gray/bitmask enumeration in chunks
        ge_count = 0
        chunk = min(total, 1 << 14)
        for start in range(0, total, chunk):
            end = min(total, start + chunk)
            idx = np.arange(start, end, dtype=np.uint32)[:, None]
            bits = (idx >> np.arange(n, dtype=np.uint32)[None, :]) & 1
            signs = np.where(bits == 1, 1.0, -1.0)
            sums = signs @ arr
            ge_count += int(np.sum(sums >= obs_sum - 1e-15))
        p_one_sided = ge_count / total
        method = "exact_paired_sign_flip_enumeration"
    else:
        rng = np.random.default_rng(seed)
        n_draws = 100000
        signs = rng.choice((-1.0, 1.0), size=(n_draws, n))
        sums = signs @ arr
        ge_count = int(np.sum(sums >= obs_sum - 1e-15))
        total = n_draws + 1
        p_one_sided = (ge_count + 1) / total
        method = "deterministic_monte_carlo_paired_sign_flip_phipson_smyth"

    return {
        "n_blocks": n,
        "mean_delta": obs_mean,
        "median_delta": float(np.median(arr)),
        "hodges_lehmann_delta": hl_median,
        "min_delta": float(np.min(arr)),
        "max_delta": float(np.max(arr)),
        "std_delta": std_ddof1,
        "cohen_d_paired": None if math.isinf(cohen_d) else cohen_d,
        "positive_blocks": positive_blocks,
        "negative_blocks": negative_blocks,
        "tail_count": int(ge_count),
        "total_flips": int(total),
        "p_value_one_sided": float(p_one_sided),
        "method": method,
    }
