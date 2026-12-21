"""Internal synthetic controls for wiping-out, synchronization and identifiability."""
from __future__ import annotations

from decimal import Decimal, localcontext
import json
import math

BOUNDARY = {
    "external_support_certified": False,
    "external_holdout_used": False,
    "human_review_signed": False,
}

try:
    import numpy as np
    from scipy.optimize import minimize
except ImportError:
    print(json.dumps({"verdict": "BLOCKED_PYTHON_ENV", **BOUNDARY}))
    raise SystemExit(2)


# ---------------------------------------------------------------------------
# Core discrete stop / MIMO helpers matching QICNLeanV2.MultivariableStopPassivity
# ---------------------------------------------------------------------------

def clamp(z: np.ndarray | float, r: np.ndarray | float):
    return np.clip(z, -r, r)


def stop_rollout_scalar(r: float, m0: float, x: np.ndarray) -> np.ndarray:
    m = np.empty(len(x), dtype=float)
    m[0] = m0
    for t in range(len(x) - 1):
        m[t + 1] = float(np.clip(m[t] + (x[t + 1] - x[t]), -r, r))
    return m


def ball_proj(z: np.ndarray, r: float) -> np.ndarray:
    nrm = float(np.linalg.norm(z))
    if nrm <= r or nrm == 0.0:
        return z.copy()
    return (r / nrm) * z


def ball_rollout(r: float, m0: np.ndarray, d_seq: np.ndarray) -> np.ndarray:
    T = len(d_seq)
    m = np.empty((T + 1, len(m0)), dtype=float)
    m[0] = m0
    for t in range(T):
        m[t + 1] = ball_proj(m[t] + d_seq[t], r)
    return m


def coupled_port(alpha: np.ndarray, C: np.ndarray, m: np.ndarray) -> np.ndarray:
    return C.T @ (alpha * m)


def solve_mimo_step(A: np.ndarray, b: np.ndarray, alpha: np.ndarray, r: np.ndarray,
                    C: np.ndarray, m: np.ndarray) -> np.ndarray:
    """Exact solution of A d + coupled_port(alpha, C, clip(m + C d, r)) = b via Huber-convex Newton/BFGS."""
    def obj_and_grad(d: np.ndarray):
        z = m + C @ d
        s = np.clip(z, -r, r)
        # Convex Huber antiderivative of clip(z, r): 0.5*s^2 + r*|z - s|
        huber = 0.5 * s ** 2 + r * np.abs(z - s)
        val = 0.5 * float(d @ (A @ d)) - float(b @ d) + float(alpha @ huber)
        grad = A @ d - b + C.T @ (alpha * s)
        return val, grad

    # Fast semismooth Newton with Armijo fallback
    d = np.linalg.solve(A + C.T @ (alpha[:, None] * C), b - C.T @ (alpha * np.clip(m, -r, r)))
    for _ in range(40):
        z = m + C @ d
        s = np.clip(z, -r, r)
        res = A @ d + C.T @ (alpha * s) - b
        if float(np.linalg.norm(res)) < 1e-13:
            return d
        active = (np.abs(z) < r).astype(float)
        J = A + C.T @ ((alpha * active)[:, None] * C)
        step = np.linalg.solve(J, -res)
        val0, grad0 = obj_and_grad(d)
        slope = float(grad0 @ step)
        t_step = 1.0
        while t_step > 1e-8:
            val1, _ = obj_and_grad(d + t_step * step)
            if val1 <= val0 + 1e-4 * t_step * slope:
                break
            t_step *= 0.5
        d = d + t_step * step
    res_opt = minimize(obj_and_grad, d, jac=True, method="BFGS", tol=1e-14)
    return res_opt.x


def simulate_mimo(M: np.ndarray, K: np.ndarray, D: np.ndarray,
                  alpha: np.ndarray, r: np.ndarray, C: np.ndarray,
                  x0: np.ndarray, v0: np.ndarray, m0: np.ndarray,
                  f_seq: np.ndarray) -> dict:
    T, k = f_seq.shape
    N = len(alpha)
    xs = np.empty((T + 1, k))
    vs = np.empty((T + 1, k))
    ms = np.empty((T + 1, N))
    qs = np.empty((T + 1, k))
    xs[0], vs[0], ms[0] = x0, v0, m0
    qs[0] = coupled_port(alpha, C, m0)
    A = 2.0 * M + 0.5 * K + D
    sat_counts = np.zeros(N, dtype=int)
    max_res = 0.0
    for t in range(T):
        rhs = f_seq[t] + 2.0 * (M @ vs[t]) - K @ xs[t]
        d = solve_mimo_step(A, rhs, alpha, r, C, ms[t])
        z = ms[t] + C @ d
        s = np.clip(z, -r, r)
        q = coupled_port(alpha, C, s)
        res = float(np.linalg.norm(A @ d + q - rhs))
        max_res = max(max_res, res)
        if not (res < 1e-11):
            raise AssertionError(f"Implicit step residual too large: {res}")
        sat_counts += (np.abs(z) >= r - 1e-12).astype(int)
        xs[t + 1] = xs[t] + d
        vs[t + 1] = 2.0 * d - vs[t]
        ms[t + 1] = s
        qs[t + 1] = q
    return {"x": xs, "v": vs, "m": ms, "q": qs, "sat_counts": sat_counts, "max_res": max_res}


# ---------------------------------------------------------------------------
# CE-M4-1: Exact wiping-out iff osc(x, T) >= 2r + exact diameter 2r - osc + graded bank
# ---------------------------------------------------------------------------

def test_ce_m4_1() -> dict:
    rng = np.random.default_rng(20260401)
    r = 1.25
    erased_count = 0
    retained_count = 0
    max_erased_gap = 0.0
    max_diameter_formula_err = 0.0

    for trial in range(300):
        T = int(rng.integers(5, 45))
        scale = 0.25 if trial < 150 else 1.2
        x = np.cumsum(rng.normal(0.0, scale, size=T + 1))
        osc = float(np.max(x) - np.min(x))
        m_hi = stop_rollout_scalar(r, +r, x)
        m_lo = stop_rollout_scalar(r, -r, x)
        # Check monotonicity and exact diameter against 10 random m0 in [-r, r]
        m0s = rng.uniform(-r, r, size=10)
        finals = [stop_rollout_scalar(r, float(m0), x)[-1] for m0 in m0s]
        for fval in finals:
            if not (m_lo[-1] - 1e-14 <= fval <= m_hi[-1] + 1e-14):
                raise AssertionError('m_lo[-1] - 1e-14 <= fval <= m_hi[-1] + 1e-14')
        worst_gap = float(m_hi[-1] - m_lo[-1])
        pred_gap = max(0.0, 2.0 * r - osc)
        if osc >= 2.0 * r:
            erased_count += 1
            max_erased_gap = max(max_erased_gap, worst_gap)
            if not (worst_gap < 1e-14):
                raise AssertionError('worst_gap < 1e-14')
        else:
            retained_count += 1
            # Attaining pair x0 - (M - r) vs x0 - (mu + r) stays strictly inside [-r, r]
            M_val, mu_val = float(np.max(x)), float(np.min(x))
            m_att1 = stop_rollout_scalar(r, x[0] - (M_val - r), x)[-1]
            m_att2 = stop_rollout_scalar(r, x[0] - (mu_val + r), x)[-1]
            att_gap = abs(m_att2 - m_att1)
            if not (abs(att_gap - pred_gap) < 1e-13):
                raise AssertionError('abs(att_gap - pred_gap) < 1e-13')
            if not (worst_gap <= pred_gap + 1e-13):
                raise AssertionError('worst_gap <= pred_gap + 1e-13')
            max_diameter_formula_err = max(max_diameter_formula_err, abs(worst_gap - pred_gap))

    if not (erased_count >= 100 and retained_count >= 100):
        raise AssertionError('erased_count >= 100 and retained_count >= 100')

    # Graded 6-layer bank: selective erasure vs retention under oscillation = 1.5
    rs = np.array([0.1, 0.25, 0.5, 1.0, 2.0, 4.0])
    # Trajectory with exact min = -0.5, max = +1.0 -> osc = 1.5
    x_graded = np.array([0.0, 0.6, -0.5, 0.3, 1.0, 0.2, 0.4])
    osc_g = float(np.max(x_graded) - np.min(x_graded))
    if not (abs(osc_g - 1.5) < 1e-15):
        raise AssertionError('abs(osc_g - 1.5) < 1e-15')
    graded_rows = []
    for ri in rs:
        hi = stop_rollout_scalar(float(ri), +float(ri), x_graded)[-1]
        lo = stop_rollout_scalar(float(ri), -float(ri), x_graded)[-1]
        gap = abs(hi - lo)
        pred = max(0.0, 2.0 * float(ri) - osc_g)
        if not (abs(gap - pred) < 1e-14):
            raise AssertionError('abs(gap - pred) < 1e-14')
        graded_rows.append({"r": float(ri), "two_r": 2.0 * float(ri), "surviving_gap": gap,
                            "predicted_gap": pred, "erased": bool(gap < 1e-14)})

    return {
        "status": "CONFIRMED",
        "erased_trials": erased_count,
        "retained_trials": retained_count,
        "max_erased_gap": max_erased_gap,
        "max_diameter_formula_err": max_diameter_formula_err,
        "graded_osc": osc_g,
        "graded_layers": graded_rows,
    }


# ---------------------------------------------------------------------------
# CE-M4-2: Vector ball stop refutation of finite-time wiping-out + exponential sync
# ---------------------------------------------------------------------------

def test_ce_m4_2() -> dict:
    rng = np.random.default_rng(20260402)
    r = 1.0
    # 2a. Exact 1-kick non-erasure in R^2 for huge kicks L = 10, 100, 1e4
    kick_rows = []
    for L in (10.0, 100.0, 1e4):
        d = np.array([L, 0.0])
        m1 = ball_proj(np.array([0.0, r]) + d, r)
        n1 = ball_proj(np.array([0.0, -r]) + d, r)
        gap = float(np.linalg.norm(m1 - n1))
        exact = 2.0 * r / math.sqrt(1.0 + (L / r) ** 2)
        if not (gap > 0.0 and abs(gap - exact) < 1e-15):
            raise AssertionError('gap > 0.0 and abs(gap - exact) < 1e-15')
        kick_rows.append({"L": L, "observed_gap": gap, "exact_formula": exact})

    # 2b. Multi-step random kicks in R^2 (20 trials, T=12): circle never collapses to a point!
    # Use 64 evenly spaced points on the circle S^1; at least one pair survives with gap > 0
    angles = np.linspace(0.0, 2.0 * math.pi, 64, endpoint=False)
    circle_pts = r * np.column_stack([np.cos(angles), np.sin(angles)])
    min_surviving_diam = float("inf")
    for _ in range(20):
        d_seq = rng.normal(0.0, 3.0, size=(12, 2))
        ends = np.array([ball_rollout(r, p, d_seq)[-1] for p in circle_pts])
        # Diameter of final image
        dists = np.linalg.norm(ends[:, None, :] - ends[None, :, :], axis=2)
        diam = float(np.max(dists))
        if not (diam > 0.0):
            raise AssertionError('diam > 0.0')
        min_surviving_diam = min(min_surviving_diam, diam)

    # 2c. Sharp radial contraction ||ballProj(u) - ballProj(v)|| <= (r / R) ||u - v||
    max_ratio_excess = -float("inf")
    for _ in range(2000):
        R = float(rng.uniform(1.2, 8.0))
        u = rng.normal(size=4)
        v = rng.normal(size=4)
        u = u * (R * float(rng.uniform(1.0, 2.0)) / float(np.linalg.norm(u)))
        v = v * (R * float(rng.uniform(1.0, 2.0)) / float(np.linalg.norm(v)))
        lhs = float(np.linalg.norm(ball_proj(u, r) - ball_proj(v, r)))
        rhs = (r / R) * float(np.linalg.norm(u - v))
        if not (lhs <= rhs + 1e-14):
            raise AssertionError('lhs <= rhs + 1e-14')
        max_ratio_excess = max(max_ratio_excess, lhs - rhs)

    # 2d. Exponential asymptotic synchronization under repeated pulses ||d_t|| = L = 5r
    L = 5.0 * r
    T_sync = 20
    # Orthogonal alternating kicks of norm L = 5r -> contraction factor <= r/(L-r) = 1/4 per step
    # Float64 rounds the two orbits to the same coordinates before step 20.
    # Recompute both projections at high precision and retain every strict check.
    with localcontext() as ctx:
        ctx.prec = 80
        radius, kick = Decimal(str(r)), Decimal(str(L))
        rate = radius / (kick - radius)
        p, q = (Decimal(0), radius), (Decimal(0), -radius)

        def advance(z, t):
            x, y = z
            if t % 2 == 0:
                x += kick
            else:
                y += kick
            scale = radius / max(radius, (x*x + y*y).sqrt())
            return x * scale, y * scale

        gaps = []
        for t in range(T_sync + 1):
            gap = sum((x - y) ** 2 for x, y in zip(p, q)).sqrt()
            gaps.append(gap)
            if not (gap > 0):
                raise AssertionError(f"Unexpected exact collapse at t={t}")
            if not (gap <= 2 * radius * rate**t):
                raise AssertionError('gap <= 2 * radius * rate**t')
            if t < T_sync:
                p, q = advance(p, t), advance(q, t)
        if not (gaps[-1] < Decimal("1e-11")):
            raise AssertionError('gaps[-1] < Decimal("1e-11")')
        upper = 2 * radius * rate**T_sync

    return {
        "status": "CONFIRMED",
        "single_kick_non_erasure": kick_rows,
        "multi_step_min_surviving_diam": min_surviving_diam,
        "radial_contraction_max_excess": max_ratio_excess,
        "exp_sync_T20_final_gap": float(gaps[-1]),
        "exp_sync_T20_upper_bound": float(upper),
    }


# ---------------------------------------------------------------------------
# CE-M4-3: Closed-loop MIMO incremental forgetting, stiction/opacity obstructions, & full sync
# ---------------------------------------------------------------------------

def test_ce_m4_3() -> dict:
    rng = np.random.default_rng(20260403)
    k, N = 2, 5
    M = np.array([[1.2, 0.15], [0.15, 0.9]])
    K = np.array([[1.5, -0.2], [-0.2, 1.1]])
    D = np.array([[0.9, 0.1], [0.1, 0.8]])
    angles = np.linspace(0.0, math.pi, N, endpoint=False)
    C = np.column_stack([np.cos(angles), np.sin(angles)])
    alpha = np.array([0.8, 1.1, 0.7, 0.9, 1.0])
    r = np.array([0.6, 0.8, 0.5, 0.7, 0.9])

    # 3a. Refutation of naive closed-loop sync: unforced stiction locks permanent offset!
    x0_a, v0_a = np.array([0.6, -0.5]), np.array([0.0, 0.0])
    m0_a = np.array([0.4, -0.5, 0.3, -0.4, 0.5])
    x0_b, v0_b = np.array([-0.4, 0.4]), np.array([0.0, 0.0])
    m0_b = np.array([-0.4, 0.5, -0.3, 0.4, -0.5])
    f_zero = np.zeros((150, k))
    tr_a = simulate_mimo(M, K, D, alpha, r, C, x0_a, v0_a, m0_a, f_zero)
    tr_b = simulate_mimo(M, K, D, alpha, r, C, x0_b, v0_b, m0_b, f_zero)
    stiction_x_gap = float(np.linalg.norm(tr_a["x"][-1] - tr_b["x"][-1]))
    stiction_m_gap = float(np.linalg.norm(tr_a["m"][-1] - tr_b["m"][-1]))
    stiction_v_gap = float(np.linalg.norm(tr_a["v"][-1] - tr_b["v"][-1]))
    if not (stiction_v_gap < 1e-10):
        raise AssertionError('stiction_v_gap < 1e-10')
    if not (stiction_x_gap > 0.1 and stiction_m_gap > 0.2):
        raise AssertionError('stiction_x_gap > 0.1 and stiction_m_gap > 0.2')

    # Two consecutive midpoint updates have a positive stiffness contribution.
    # Check all time pairs and require the old sign to fail on the same data.
    dx = np.diff(tr_a["x"] - tr_b["x"], axis=0)
    dv = tr_a["v"] - tr_b["v"]
    dq = tr_a["q"] - tr_b["q"]
    lhs = 4.0 * (dv[1:-1] @ M.T)
    base = (dx[:-1] @ (2 * M - D).T + dx[1:] @ (2 * M + D).T
            + dq[2:] - dq[1:-1])
    stiffness = 0.5 * ((dx[:-1] + dx[1:]) @ K.T)
    residual = float(np.max(np.abs(lhs - (base + stiffness))))
    wrong_sign = float(np.max(np.abs(lhs - (base - stiffness))))
    if not (residual < 1e-11 and wrong_sign > 0.1):
        raise AssertionError("Relative two-step stiffness sign")

    # Verify incremental passivity dissipation inequality at EVERY step
    gamma_D = float(np.min(np.linalg.eigvalsh(D)))
    def inc_energy(dx, dv, dm):
        return 0.5 * (float(dv @ (M @ dv)) + float(dx @ (K @ dx)) + float(alpha @ (dm ** 2)))

    max_diss_violation = -float("inf")
    for t in range(150):
        E_t = inc_energy(tr_a["x"][t] - tr_b["x"][t], tr_a["v"][t] - tr_b["v"][t],
                         tr_a["m"][t] - tr_b["m"][t])
        E_next = inc_energy(tr_a["x"][t + 1] - tr_b["x"][t + 1], tr_a["v"][t + 1] - tr_b["v"][t + 1],
                            tr_a["m"][t + 1] - tr_b["m"][t + 1])
        ddx = (tr_a["x"][t + 1] - tr_b["x"][t + 1]) - (tr_a["x"][t] - tr_b["x"][t])
        ddm = (tr_a["m"][t + 1] - tr_b["m"][t + 1]) - (tr_a["m"][t] - tr_b["m"][t])
        viol = (E_next - E_t) + gamma_D * float(ddx @ ddx) + 0.5 * float(alpha @ (ddm ** 2))
        max_diss_violation = max(max_diss_violation, viol)
    if not (max_diss_violation < 1e-12):
        raise AssertionError('max_diss_violation < 1e-12')

    # 3b. Positive theorem M4-T3: persistent large 2D rotating forcing sweeps EVERY stop into
    # saturation recurrently -> COMPLETE synchronization (x, v, m) from arbitrary initial states!
    T_full = 260
    ts = np.arange(T_full, dtype=float)
    f_rot = np.column_stack([12.0 * np.cos(0.37 * ts), 12.0 * np.sin(0.53 * ts)])
    tr_fa = simulate_mimo(M, K, D, alpha, r, C, x0_a, np.array([1.2, -0.8]), m0_a, f_rot)
    tr_fb = simulate_mimo(M, K, D, alpha, r, C, x0_b, np.array([-0.9, 1.1]), m0_b, f_rot)
    if not (np.all(tr_fa["sat_counts"] >= 40) and np.all(tr_fb["sat_counts"] >= 40)):
        raise AssertionError('np.all(tr_fa["sat_counts"] >= 40) and np.all(tr_fb["sat_counts"] >= 40)')
    sync_x_err = float(np.linalg.norm(tr_fa["x"][-1] - tr_fb["x"][-1]))
    sync_v_err = float(np.linalg.norm(tr_fa["v"][-1] - tr_fb["v"][-1]))
    sync_m_err = float(np.linalg.norm(tr_fa["m"][-1] - tr_fb["m"][-1]))
    if not (sync_x_err < 1e-10 and sync_v_err < 1e-10 and sync_m_err < 1e-10):
        raise AssertionError('sync_x_err < 1e-10 and sync_v_err < 1e-10 and sync_m_err < 1e-10')

    # 3c. Integrator K = 0 under same large forcing: dx, v, q synchronize, but x offset can persist!
    tr_ia = simulate_mimo(M, np.zeros((k, k)), D, alpha, r, C,
                          np.array([1.5, -1.0]), np.array([0.4, -0.3]), m0_a, f_rot)
    tr_ib = simulate_mimo(M, np.zeros((k, k)), D, alpha, r, C,
                          np.array([-0.5, 0.8]), np.array([-0.2, 0.5]), m0_b, f_rot)
    int_dx_err = float(np.linalg.norm((tr_ia["x"][-1] - tr_ia["x"][-2]) - (tr_ib["x"][-1] - tr_ib["x"][-2])))
    int_v_err = float(np.linalg.norm(tr_ia["v"][-1] - tr_ib["v"][-1]))
    int_q_err = float(np.linalg.norm(tr_ia["q"][-1] - tr_ib["q"][-1]))
    int_x_offset = float(np.linalg.norm(tr_ia["x"][-1] - tr_ib["x"][-1]))
    if not (int_dx_err < 1e-10 and int_v_err < 1e-10 and int_q_err < 1e-10):
        raise AssertionError('int_dx_err < 1e-10 and int_v_err < 1e-10 and int_q_err < 1e-10')
    if not (int_x_offset > 0.5):
        raise AssertionError('int_x_offset > 0.5')

    return {
        "status": "CONFIRMED",
        "relative_two_step_max_error": residual,
        "negative_stiffness_control_error": wrong_sign,
        "max_incremental_dissipation_violation": max_diss_violation,
        "stiction_locked_x_gap": stiction_x_gap,
        "stiction_locked_m_gap": stiction_m_gap,
        "stiction_final_v_gap": stiction_v_gap,
        "recurrent_sat_sync_x_err": sync_x_err,
        "recurrent_sat_sync_v_err": sync_v_err,
        "recurrent_sat_sync_m_err": sync_m_err,
        "integrator_K0_v_err": int_v_err,
        "integrator_K0_q_err": int_q_err,
        "integrator_K0_persistent_x_offset": int_x_offset,
    }


# ---------------------------------------------------------------------------
# CE-M4-4: Falsification of "Gram + Zonotope alone identify a bank" (multi-threshold split)
# ---------------------------------------------------------------------------

def test_ce_m4_4() -> dict:
    rng = np.random.default_rng(20260404)
    # 4a. Exact rational 2D single-axis witness:
    # Bank A: two stops along e1 with (w, tau) = (1, 1) and (1, 2) -> Gram = diag(2,0), Z = [-3,3]x{0}
    # Bank B: one stop along e1 with (w, tau) = (2, 3/2)          -> Gram = diag(2,0), Z = [-3,3]x{0}
    C_a = np.array([[1.0, 0.0], [1.0, 0.0]])
    a_a, r_a = np.array([1.0, 1.0]), np.array([1.0, 2.0])
    C_b = np.array([[1.0, 0.0]])
    a_b, r_b = np.array([2.0]), np.array([1.5])
    G_a = C_a.T @ (a_a[:, None] * C_a)
    G_b = C_b.T @ (a_b[:, None] * C_b)
    gram_err = float(np.max(np.abs(G_a - G_b)))
    if not (gram_err == 0.0):
        raise AssertionError('gram_err == 0.0')
    # Check zonotope support function across 500 random directions
    dirs = rng.normal(size=(500, 2))
    supp_a = np.sum((a_a * r_a)[None, :] * np.abs(dirs @ C_a.T), axis=1)
    supp_b = np.sum((a_b * r_b)[None, :] * np.abs(dirs @ C_b.T), axis=1)
    zono_err = float(np.max(np.abs(supp_a - supp_b)))
    if not (zono_err < 1e-14):
        raise AssertionError('zono_err < 1e-14')
    # Dynamic plastic separation at d = (3/2, 0) from zero memory: 5/2 vs 3
    d_probe = np.array([1.5, 0.0])
    q_a = coupled_port(a_a, C_a, np.clip(C_a @ d_probe, -r_a, r_a))
    q_b = coupled_port(a_b, C_b, np.clip(C_b @ d_probe, -r_b, r_b))
    if not (abs(q_a[0] - 2.5) < 1e-15 and abs(q_b[0] - 3.0) < 1e-15):
        raise AssertionError('abs(q_a[0] - 2.5) < 1e-15 and abs(q_b[0] - 3.0) < 1e-15')
    sep_1axis = float(np.linalg.norm(q_a - q_b))

    # 4b. Multi-axis 2D witness: 6 stops (3 Mercedes axes x 2 thresholds) vs 3 stops (same 3 axes)
    ang3 = np.array([0.0, 2.0 * math.pi / 3.0, 4.0 * math.pi / 3.0])
    U3 = np.column_stack([np.cos(ang3), np.sin(ang3)])
    C6 = np.vstack([U3, U3])
    a6 = np.array([1.0, 1.0, 1.0, 1.0, 1.0, 1.0])
    r6 = np.array([0.5, 0.5, 0.5, 1.5, 1.5, 1.5])
    # Matched 3-stop bank: w = 2.0, tau = (0.5 + 1.5) / 2 = 1.0 -> same Gram (3*I_2) & same zonotope!
    C3 = U3.copy()
    a3 = np.array([2.0, 2.0, 2.0])
    r3 = np.array([1.0, 1.0, 1.0])
    G6 = C6.T @ (a6[:, None] * C6)
    G3 = C3.T @ (a3[:, None] * C3)
    hex_gram_err = float(np.max(np.abs(G6 - G3)))
    hex_zono_err = float(np.max(np.abs(
        np.sum((a6 * r6)[None, :] * np.abs(dirs @ C6.T), axis=1) -
        np.sum((a3 * r3)[None, :] * np.abs(dirs @ C3.T), axis=1)
    )))
    if not (hex_gram_err < 1e-14 and hex_zono_err < 1e-14):
        raise AssertionError('hex_gram_err < 1e-14 and hex_zono_err < 1e-14')
    d_hex = np.array([1.0, 0.0])
    q6 = coupled_port(a6, C6, np.clip(C6 @ d_hex, -r6, r6))
    q3 = coupled_port(a3, C3, np.clip(C3 @ d_hex, -r3, r3))
    hex_sep = float(np.linalg.norm(q6 - q3))
    if not (abs(hex_sep - 0.5) < 1e-14):
        raise AssertionError('abs(hex_sep - 0.5) < 1e-14')

    return {
        "status": "CONFIRMED",
        "single_axis_gram_err": gram_err,
        "single_axis_zonotope_err": zono_err,
        "single_axis_plastic_sep": sep_1axis,
        "hex_6_vs_3_gram_err": hex_gram_err,
        "hex_6_vs_3_zonotope_err": hex_zono_err,
        "hex_6_vs_3_plastic_sep": hex_sep,
    }


# ---------------------------------------------------------------------------
# CE-M4-5: Constructive Global Identifiability in R^2 & R^3 from UNKNOWN m0 + K decoupling
#          + Bolker static zonotope recovery (closing M2's open conjecture!)
# ---------------------------------------------------------------------------

def canonical_measure(alpha: np.ndarray, r: np.ndarray, C: np.ndarray) -> dict[tuple, float]:
    """Canonical merged weight table W_B({+-u}, tau) rounded only for key matching."""
    out: dict[tuple, float] = {}
    for ai, ri, ci in zip(alpha, r, C):
        nrm = float(np.linalg.norm(ci))
        if not (nrm > 0 and ai > 0 and ri > 0):
            raise AssertionError('nrm > 0 and ai > 0 and ri > 0')
        u = ci / nrm
        # Canonicalize sign so first nonzero coordinate is positive
        for coord in u:
            if abs(coord) > 1e-12:
                if coord < 0:
                    u = -u
                break
        tau = float(ri / nrm)
        w = float(ai * nrm * nrm)
        # Merge matching ({+-u}, tau) within 1e-9
        found = None
        for key in out:
            u_k, tau_k = np.array(key[0]), key[1]
            if abs(tau - tau_k) < 1e-9 and min(np.linalg.norm(u - u_k), np.linalg.norm(u + u_k)) < 1e-9:
                found = key
                break
        if found is None:
            out[(tuple(float(x) for x in u), float(tau))] = w
        else:
            out[found] += w
    return out


def test_ce_m4_5() -> dict:
    rng = np.random.default_rng(20260405)

    # Include zero radius, both yield points, interior and exterior inputs.
    max_scalar_err = 0.0
    for radius in (0.0, 0.25, 1.0, 2.0):
        for m0 in (-radius, -0.25 * radius, 0.0, radius):
            x = np.array([-4.0, -radius, -radius / 2, 0.0, radius / 2, radius, 4.0])
            pos = clamp(m0 + 2 * radius, radius)
            neg = clamp(m0 - 2 * radius, radius)
            recovered = -0.5 * (clamp(pos - 2 * x, radius) + clamp(neg - 2 * x, radius))
            np.testing.assert_allclose(recovered, clamp(x, radius), rtol=0, atol=1e-15)
            max_scalar_err = max(max_scalar_err, float(np.max(np.abs(recovered - clamp(x, radius)))))
    # Original scalar and one-channel witness with r = 1, m0 = 0, x = -1.
    if (1 - clamp(1 + 2, 1)) / 2 == clamp(-1, 1):
        raise AssertionError("Single positive saturation must fail on negative input")

    def run_dim_identifiability(k: int, C_raw: np.ndarray, a_raw: np.ndarray,
                                r_raw: np.ndarray, K_true: np.ndarray) -> dict:
        # Unknown arbitrary initial memory m0 in prod [-r_i, r_i]
        m0_unknown = rng.uniform(-1.0, 1.0, size=len(a_raw)) * r_raw

        def black_box_total(v_seq: np.ndarray) -> np.ndarray:
            """Black-box I/O oracle starting from UNKNOWN m0_unknown: outputs K v_t + q_t."""
            m = m0_unknown.copy()
            x_prev = np.zeros(k)
            out = np.empty((len(v_seq), k))
            for t, x_cur in enumerate(v_seq):
                m = np.clip(m + C_raw @ (x_cur - x_prev), -r_raw, r_raw)
                out[t] = K_true @ x_cur + coupled_port(a_raw, C_raw, m)
                x_prev = x_cur
            return out

        # 1. Exact recovery of linear spring K via asymptotic slope s -> infinity (1e7 vs 2e7)
        K_rec = np.zeros((k, k))
        S_big = 1e7
        for j in range(k):
            ej = np.zeros(k)
            ej[j] = 1.0
            resp = black_box_total(np.array([S_big * ej, 2.0 * S_big * ej]))
            K_rec[:, j] = (resp[1] - resp[0]) / S_big
        K_err = float(np.max(np.abs(K_rec - K_true)))
        if not (K_err < 1e-9):
            raise AssertionError('K_err < 1e-9')

        # 2. Both pulses are fixed before querying v. The fixture includes antipodal
        # axes. Neither branch needs access to the port at a prescribed memory.
        w = 4.0 * np.arange(1, k + 1, dtype=float) ** 2
        projections = C_raw @ w
        if not (np.all(np.abs(projections) >= 2 * r_raw)
                and np.min(projections) < 0 < np.max(projections)):
            raise AssertionError("Both orientations must be saturated")

        def wiped_phi_oracle(v: np.ndarray) -> np.ndarray:
            def reversed_port(pulse):
                end = pulse - 2.0 * v
                return black_box_total(np.array([pulse, end]))[1] - K_rec @ end

            return -0.5 * (reversed_port(w) + reversed_port(-w))

        max_reversal_err = 0.0
        probes = [np.zeros(k), -np.ones(k), np.ones(k)]
        probes.extend(rng.normal(0.0, 1.5, size=k) for _ in range(40))
        for v in probes:
            phi_rec = wiped_phi_oracle(v)
            phi_true = coupled_port(a_raw, C_raw, np.clip(C_raw @ v, -r_raw, r_raw))
            err = float(np.linalg.norm(phi_rec - phi_true))
            if not err < 1e-9:
                raise AssertionError("Two-branch bank reversal")
            max_reversal_err = max(max_reversal_err, err)

        # 3. Verify exact hyperplane centered-second-difference formula recovers EVERY canonical weight W_B(u, tau)
        #    AND returns 0.0 on off-support (u, tau) pairs!
        truth = canonical_measure(a_raw, r_raw, C_raw)
        all_axes = [np.array(key[0]) for key in truth]
        all_taus = [key[1] for key in truth]
        max_weight_err = 0.0
        for key, w_true in truth.items():
            u = np.array(key[0])
            tau = key[1]
            # Pick a generic point v0 = tau*u + w_perp avoiding all other hyperplanes
            for _ in range(100):
                z = rng.normal(size=k)
                w_perp = z - float(z @ u) * u
                v0 = tau * u + w_perp
                gaps = []
                for ua, ta in zip(all_axes, all_taus):
                    same = (abs(ta - tau) < 1e-9 and
                            min(np.linalg.norm(ua - u), np.linalg.norm(ua + u)) < 1e-9)
                    if not same:
                        gaps.append(abs(abs(float(ua @ v0)) - ta))
                min_gap = min(gaps) if gaps else 1.0
                if min_gap > 1e-2:
                    break
            h = min(tau, min_gap) * 0.25
            # Evaluate Phi_B directly on v0 + h u, v0, v0 - h u (via wiped-out oracle!)
            sd = (wiped_phi_oracle(v0 + h * u) - 2.0 * wiped_phi_oracle(v0) + wiped_phi_oracle(v0 - h * u)) / h
            w_rec = -float(sd @ u)
            max_weight_err = max(max_weight_err, abs(w_rec - w_true))
        if not (max_weight_err < 1e-8):
            raise AssertionError('max_weight_err < 1e-8')

        # Negative check: off-support (u_fake, tau_fake) yields weight ~ 0!
        u_fake = rng.normal(size=k)
        u_fake /= float(np.linalg.norm(u_fake))
        tau_fake = 1.2345
        v0_f = tau_fake * u_fake
        h_f = 1e-4
        sd_f = (wiped_phi_oracle(v0_f + h_f * u_fake) - 2.0 * wiped_phi_oracle(v0_f)
                + wiped_phi_oracle(v0_f - h_f * u_fake)) / h_f
        off_support_w = abs(float(sd_f @ u_fake))
        if not (off_support_w < 1e-7):
            raise AssertionError('off_support_w < 1e-7')

        # 4. Verify Bolker static zonotope second-difference recovers summed axis yield forces F_B(u)!
        axis_forces: dict[tuple, float] = {}
        for (u_tup, tau), w in truth.items():
            found = None
            u_arr = np.array(u_tup)
            for ak in axis_forces:
                ak_arr = np.array(ak)
                if min(np.linalg.norm(u_arr - ak_arr), np.linalg.norm(u_arr + ak_arr)) < 1e-9:
                    found = ak
                    break
            if found is None:
                axis_forces[u_tup] = w * tau
            else:
                axis_forces[found] += w * tau

        def zono_supp(e: np.ndarray) -> float:
            return float(np.sum((a_raw * r_raw) * np.abs(C_raw @ e)))

        max_bolker_err = 0.0
        uniq_axes = [np.array(ak) for ak in axis_forces]
        for ak, F_true in axis_forces.items():
            u = np.array(ak)
            for _ in range(100):
                z = rng.normal(size=k)
                e0 = z - float(z @ u) * u
                e0 /= float(np.linalg.norm(e0))
                other_dots = [abs(float(ua @ e0)) for ua in uniq_axes
                              if min(np.linalg.norm(ua - u), np.linalg.norm(ua + u)) > 1e-9]
                mg = min(other_dots) if other_dots else 1.0
                if mg > 1e-2:
                    break
            h_b = mg * 0.25
            F_rec = (zono_supp(e0 + h_b * u) - 2.0 * zono_supp(e0) + zono_supp(e0 - h_b * u)) / (2.0 * h_b)
            max_bolker_err = max(max_bolker_err, abs(F_rec - F_true))
        if not (max_bolker_err < 1e-12):
            raise AssertionError('max_bolker_err < 1e-12')

        return {
            "dim_k": k, "raw_stops_N": len(a_raw), "canonical_pairs_M": len(truth),
            "unique_axes": len(axis_forces),
            "K_decoupling_err": K_err,
            "wiped_reversal_max_err": max_reversal_err,
            "canonical_weight_max_err": max_weight_err,
            "off_support_false_weight": off_support_w,
            "bolker_zonotope_axis_force_max_err": max_bolker_err,
        }

    # Case R^2: N = 9 raw stops (including split stops, sign flips, scaled c_i, and multi-threshold axes!)
    C2 = np.array([
        [1.0, 0.0],
        [-2.0, 0.0],     # same axis as #0 with same tau -> merges!
        [1.0, 0.0],      # same axis as #0 with DIFFERENT tau -> distinct!
        [0.0, 1.5],
        [0.0, -0.5],     # same axis as #3 with same tau -> merges!
        [1.0, 1.0],
        [-1.0, 2.0],
        [1.0, -2.0],     # same axis as #6 with different tau -> distinct!
        [2.0, -1.0],
    ])
    a2 = np.array([1.2, 0.4, 0.9, 0.8, 3.6, 0.7, 0.5, 0.6, 1.1])
    r2 = np.array([0.8, 1.6, 1.5, 0.9, 0.3, 1.0, 0.7, 1.8, 0.6])
    K2 = np.array([[2.3, -0.4], [-0.4, 1.7]])
    res2 = run_dim_identifiability(2, C2, a2, r2, K2)

    # Case R^3: N = 10 raw stops with splits, sign flips, and multi-thresholds
    C3 = np.array([
        [1.0, 0.0, 0.0],
        [-1.5, 0.0, 0.0],  # merges with #0 (same tau = 0.7)
        [1.0, 0.0, 0.0],   # distinct tau = 1.6 on same axis
        [0.0, 1.0, 0.0],
        [0.0, 0.0, 1.0],
        [1.0, 1.0, 0.0],
        [1.0, 0.0, 1.0],
        [0.0, 1.0, -1.0],
        [1.0, 1.0, 1.0],
        [-2.0, -2.0, -2.0], # merges with #8 (same tau)
    ])
    a3 = np.array([1.0, 0.5, 0.8, 1.3, 0.9, 0.7, 1.1, 0.6, 0.4, 0.25])
    r3 = np.array([0.7, 1.05, 1.6, 0.9, 1.1, 0.8, 1.2, 0.75, 0.5, 1.0])
    K3 = np.array([[1.8, 0.2, -0.1], [0.2, 1.4, 0.3], [-0.1, 0.3, 2.1]])
    res3 = run_dim_identifiability(3, C3, a3, r3, K3)

    return {"status": "CONFIRMED", "scalar_reversal_max_err": max_scalar_err,
            "R2": res2, "R3": res3}


# ---------------------------------------------------------------------------
# CE-M4-6: Invasiveness-Identifiability Duality (Observer Effect on Graded Memory)
# ---------------------------------------------------------------------------

def test_ce_m4_6() -> dict:
    # 4-layer 2D bank: two shallow layers (tau = 0.3, 0.6) along e1,e2 + two deep layers (tau = 2.0)
    # Compare Bank A (deep layers: square N=2 with alpha=3/2, tau=2.0)
    # vs      Bank B (deep layers: hexagon N=3 with alpha=1, tau=2.0) -> SAME deep Gram (3/2 I_2)!
    ang3 = np.array([0.0, 2.0 * math.pi / 3.0, 4.0 * math.pi / 3.0])
    U3 = np.column_stack([np.cos(ang3), np.sin(ang3)])
    C_sh = np.eye(2)
    a_sh, r_sh = np.array([1.0, 1.0]), np.array([0.3, 0.6])

    C_A = np.vstack([C_sh, np.eye(2)])
    a_A = np.concatenate([a_sh, [1.5, 1.5]])
    r_A = np.concatenate([r_sh, [2.0, 2.0]])

    C_B = np.vstack([C_sh, U3])
    a_B = np.concatenate([a_sh, [1.0, 1.0, 1.0]])
    r_B = np.concatenate([r_sh, [2.0, 2.0, 2.0]])

    # Non-invasive probe starting at 0 with max |x(t) - x(0)| = 1.5 < 2.0 (osc = 3.0 >= 2*0.6):
    # wipes out shallow layers (2*0.3=0.6, 2*0.6=1.2) while staying strictly below deep yield (tau = 2.0)!
    ts = np.linspace(0.0, 4.0 * math.pi, 80)
    x_noninv = np.vstack([[0.0, 0.0], np.column_stack([1.5 * np.cos(ts), 1.5 * np.sin(ts)])])
    m_A1 = np.array([0.25, -0.5, 0.2, -0.3])
    m_A2 = np.array([-0.25, 0.5, 0.2, -0.3])  # different shallow, same deep
    # Rollout both from zero deep memory to check Bank A vs Bank B indistinguishability
    def rollout_bank(C, a, r, m0, x_seq):
        m = m0.copy()
        qs = np.empty((len(x_seq), 2))
        qs[0] = coupled_port(a, C, m)
        for t in range(len(x_seq) - 1):
            m = np.clip(m + C @ (x_seq[t + 1] - x_seq[t]), -r, r)
            qs[t + 1] = coupled_port(a, C, m)
        return m, qs

    m_A1_end, _ = rollout_bank(C_A, a_A, r_A, m_A1, x_noninv)
    m_A2_end, _ = rollout_bank(C_A, a_A, r_A, m_A2, x_noninv)
    shallow_erased_gap = float(np.linalg.norm(m_A1_end[:2] - m_A2_end[:2]))
    if not (shallow_erased_gap < 1e-14):
        raise AssertionError('shallow_erased_gap < 1e-14')

    # Deep memory (0.3 vs -0.3) survives non-invasive probe AND Bank A == Bank B on zero deep init
    _, q_A_zero = rollout_bank(C_A, a_A, r_A, np.zeros(4), x_noninv)
    _, q_B_zero = rollout_bank(C_B, a_B, r_B, np.zeros(5), x_noninv)
    deep_arch_noninv_diff = float(np.max(np.abs(q_A_zero - q_B_zero)))
    if not (deep_arch_noninv_diff < 1e-14):
        raise AssertionError('deep_arch_noninv_diff < 1e-14')

    m_d1_end, _ = rollout_bank(C_A, a_A, r_A, np.array([0.0, 0.0, 0.3, -0.3]), x_noninv)
    m_d2_end, _ = rollout_bank(C_A, a_A, r_A, np.array([0.0, 0.0, -0.3, 0.3]), x_noninv)
    deep_retained_gap = float(np.linalg.norm(m_d1_end[2:] - m_d2_end[2:]))
    if not (abs(deep_retained_gap - math.sqrt(0.6 ** 2 + 0.6 ** 2)) < 1e-13):
        raise AssertionError('abs(deep_retained_gap - math.sqrt(0.6 ** 2 + 0.6 ** 2)) < 1e-13')

    # Invasive probe of amplitude 4.5 (osc = 9.0 >= 2*2.0): separates Bank A vs Bank B AND erases deep memory!
    x_inv = np.column_stack([4.5 * np.cos(ts), 4.5 * np.sin(ts)])
    _, q_A_inv = rollout_bank(C_A, a_A, r_A, np.zeros(4), x_inv)
    _, q_B_inv = rollout_bank(C_B, a_B, r_B, np.zeros(5), x_inv)
    deep_arch_inv_diff = float(np.max(np.abs(q_A_inv - q_B_inv)))
    if not (deep_arch_inv_diff > 0.9):
        raise AssertionError('deep_arch_inv_diff > 0.9')

    m_d1_inv, _ = rollout_bank(C_A, a_A, r_A, np.array([0.0, 0.0, 0.3, -0.3]), x_inv)
    m_d2_inv, _ = rollout_bank(C_A, a_A, r_A, np.array([0.0, 0.0, -0.3, 0.3]), x_inv)
    deep_erased_inv_gap = float(np.linalg.norm(m_d1_inv[2:] - m_d2_inv[2:]))
    if not (deep_erased_inv_gap < 1e-14):
        raise AssertionError('deep_erased_inv_gap < 1e-14')

    return {
        "status": "CONFIRMED",
        "noninvasive_shallow_erased_gap": shallow_erased_gap,
        "noninvasive_deep_retained_gap": deep_retained_gap,
        "noninvasive_deep_arch_A_vs_B_diff": deep_arch_noninv_diff,
        "invasive_deep_arch_A_vs_B_diff": deep_arch_inv_diff,
        "invasive_deep_erased_gap": deep_erased_inv_gap,
    }


def main() -> None:
    results = {
        "CE_M4_1_wiping_out_iff_and_graded": test_ce_m4_1(),
        "CE_M4_2_ball_stop_no_finite_erasure_and_exp_sync": test_ce_m4_2(),
        "CE_M4_3_closed_loop_forgetting_stiction_and_sync": test_ce_m4_3(),
        "CE_M4_4_same_gram_and_zonotope_different_bank": test_ce_m4_4(),
        "CE_M4_5_global_identifiability_R2_R3_and_bolker": test_ce_m4_5(),
        "CE_M4_6_invasiveness_identifiability_duality": test_ce_m4_6(),
    }
    print(json.dumps({"verdict": "M4_WIPINGOUT_IDENTIFIABILITY_PASS", **BOUNDARY,
                      "families": results}, allow_nan=False, indent=2))


if __name__ == "__main__":
    main()
