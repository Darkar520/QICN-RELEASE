"""Equal-budget SISO free-run models for Subfase C (EMPS, Silverbox, Bouc-Wen).

All four protagonist families share an exact ceiling of 128 trainable parameters
and <= 1024 scalar arithmetic operations per step. Observed outputs enter only
through the explicit N=32 prefix argument; the scoring target is never passed.
"""
from dataclasses import asdict, dataclass
from functools import partial
import numpy as np
from scipy.optimize import minimize
import jax
jax.config.update("jax_enable_x64", True)
import jax.numpy as jnp

from campaign_recurrent import Design, FLAGS, SEEDS, check_gradient as check_rec_gradient
from campaign_recurrent import design as rec_design, fit_seed as fit_rec_seed, forward as rec_forward, optimize

TRAINABLE_BUDGET = 128
OPS_BUDGET = 1024
PREFIX_LEN = 32
NORM_OVERHEAD = 4  # mean_u, std_u, mean_y, std_y fitted strictly on train


@dataclass(frozen=True)
class StopPlantSpec:
    family: str  # "QICN_stop" or "LINEAR_SS"
    blocks: int  # number of 2x2 Schur-stable rotation-contraction blocks
    stops: int   # number of bilateral stop operators (0 for LINEAR_SS)
    taps: int    # input FIR lags u_{t-1..t-taps}

    @property
    def nx(self):
        return 2 * self.blocks

    def shapes(self):
        nx, b, m = self.nx, self.blocks, self.stops
        parts = [
            (b,),   # raw_rho -> rho = 0.99995 * sigmoid(raw_rho) in (0, 0.99995)
            (b,),   # raw_theta -> theta = pi * tanh(raw_theta)
            (nx,),  # B input gains
            (nx,),  # L_obs prefix-only observer gains (strictly zero for t >= prefix)
        ]
        if m > 0:
            parts.extend([
                (nx,),  # C_z plant-to-stop scalar sensor map
                (m,),   # raw_r -> r = softplus(raw_r) > 0 bilateral stop radii
            ])
        feat = m + nx + 2 + self.taps  # stops + x + u_t + bias + input lags
        parts.append((feat, 1))  # linear readout W_out
        return parts

    @property
    def size(self):
        return sum(int(np.prod(s)) for s in self.shapes())

    def split(self, vec):
        pos, out = 0, []
        for shape in self.shapes():
            end = pos + int(np.prod(shape))
            out.append(vec[pos:end].reshape(shape))
            pos = end
        return out

    @property
    def state_dim(self):
        return self.nx + self.stops + (1 if self.stops > 0 else 0) + self.taps

    @property
    def ops_per_step(self):
        # 2x2 block: 4 muls + 2 adds + 2 input muls + 2 adds = 10 ops per block
        plant_ops = 10 * self.blocks
        stop_ops = (2 * self.nx + 1 + self.stops) if self.stops > 0 else 0
        feat = self.shapes()[-1][0]
        readout_ops = 2 * feat
        return int(plant_ops + stop_ops + readout_ops)


def make_specs():
    qicn = StopPlantSpec("QICN_stop", blocks=3, stops=46, taps=4)
    lin = StopPlantSpec("LINEAR_SS", blocks=3, stops=0, taps=4)
    gru = rec_design("gru", 1, 1, TRAINABLE_BUDGET, 0, equalize=True)
    leaky = rec_design("leaky", 1, 1, TRAINABLE_BUDGET, 0, equalize=True)
    narx = rec_design("narx", 1, 1, TRAINABLE_BUDGET, 0, equalize=True)
    for name, sp in (("QICN_stop", qicn), ("R_gru", gru), ("R_leaky", leaky), ("R_narx", narx)):
        if sp.size > TRAINABLE_BUDGET or sp.ops_per_step > OPS_BUDGET:
            raise ValueError(f"BLOCKED_HYSTERESIS_BUDGET {name}: {sp.size}/{TRAINABLE_BUDGET}, {sp.ops_per_step}/{OPS_BUDGET}")
    return {"QICN_stop": qicn, "R_gru": gru, "R_leaky": leaky, "R_narx": narx, "LINEAR_SS": lin}


def init_stop_plant(spec, seed):
    rng = np.random.default_rng(seed)
    b, nx, m = spec.blocks, spec.nx, spec.stops
    # Span slow near-integrator, mid-band, and fast resonant modes across seeds.
    base_rho = np.array([0.996, 0.94, 0.78])[:b]
    base_theta = np.array([0.02, 0.35, 1.15])[:b]
    jitter = rng.normal(0.0, 0.15, b)
    raw_rho = np.log(base_rho / (0.99995 - base_rho)) + jitter
    raw_theta = np.arctanh(np.clip((base_theta + rng.normal(0.0, 0.08, b)) / np.pi, -0.92, 0.92))
    B = rng.normal(0.0, 0.25 / np.sqrt(nx), (nx,))
    L_obs = rng.normal(0.0, 0.15 / np.sqrt(nx), (nx,))
    cells = [raw_rho, raw_theta, B, L_obs]
    if m > 0:
        C_z = rng.normal(0.0, 0.5 / np.sqrt(nx), (nx,))
        radii = np.geomspace(0.015, 2.5, m) * np.exp(rng.normal(0.0, 0.05, m))
        raw_r = np.log(np.expm1(radii))
        cells.extend([C_z, raw_r])
    feat = spec.shapes()[-1][0]
    W_out = rng.normal(0.0, 0.05 / np.sqrt(feat), (feat, 1))
    cells.append(W_out)
    return np.concatenate([c.ravel() for c in cells])


@partial(jax.jit, static_argnums=(0, 4))
def forward_stop_plant(spec, vec, u, prefix, features=False):
    parts = spec.split(vec)
    raw_rho, raw_theta, B, L_obs = parts[:4]
    if spec.stops > 0:
        C_z, raw_r, W_out = parts[4], parts[5], parts[6]
        radius = jax.nn.softplus(raw_r)
    else:
        W_out = parts[4]
        C_z = radius = None

    rho = 0.99995 * jax.nn.sigmoid(raw_rho)
    theta = jnp.pi * jnp.tanh(raw_theta)
    c_rot = rho * jnp.cos(theta)
    s_rot = rho * jnp.sin(theta)

    batch = u.shape[1]
    x0 = jnp.zeros((batch, spec.nx))
    m0 = jnp.zeros((batch, max(1, spec.stops)))
    z0 = jnp.zeros((batch, 1))
    delay0 = jnp.zeros((batch, max(1, spec.taps)))
    padded = jnp.pad(prefix, ((0, len(u) - len(prefix)), (0, 0), (0, 0)))
    use_flags = jnp.arange(len(u)) < len(prefix)

    def step(state, args):
        x, mem, z_prev, delay = state
        inp, obs, use_obs = args
        # Exact Schur-stable 2x2 block rotation-contraction + exogenous drive.
        x_pairs = x.reshape(batch, spec.blocks, 2)
        xr = x_pairs[:, :, 0]
        xi = x_pairs[:, :, 1]
        nxr = xr * c_rot - xi * s_rot
        nxi = xr * s_rot + xi * c_rot
        x_next = jnp.stack((nxr, nxi), axis=-1).reshape(batch, spec.nx) + inp * B[None, :]
        if spec.stops > 0:
            z_cur = (x_next @ C_z)[:, None]
            dz = z_cur - z_prev
            mem_next = jnp.clip(mem + dz, -radius[None, :], radius[None, :])
            cols = [mem_next, x_next, inp, jnp.ones_like(inp), delay[:, :spec.taps]]
        else:
            z_cur = z_prev
            mem_next = mem
            cols = [x_next, inp, jnp.ones_like(inp), delay[:, :spec.taps]]
        phi = jnp.concatenate(cols, axis=-1)
        yhat = phi @ W_out
        # Prefix-only observer correction; strictly zero for all t >= len(prefix).
        err = jnp.where(use_obs, obs - yhat, 0.0)
        x_corr = x_next + err * L_obs[None, :]
        next_delay = jnp.concatenate((inp, delay[:, :-1]), axis=-1) if spec.taps > 1 else inp
        return (x_corr, mem_next, z_cur, next_delay), (phi if features else yhat)

    return jax.lax.scan(step, (x0, m0, z0, delay0), (u, padded, use_flags))[1]


@partial(jax.jit, static_argnums=(0,))
def loss_stop_plant(spec, vec, u, prefix, target):
    pred = forward_stop_plant(spec, vec, u, prefix)[len(prefix):]
    return jnp.mean((pred - target) ** 2)


loss_grad_stop_plant = jax.jit(jax.value_and_grad(loss_stop_plant, argnums=1), static_argnums=(0,))


def check_stop_plant_gradient(spec):
    rng = np.random.default_rng(7131)
    v = init_stop_plant(spec, 271)
    u = rng.normal(0.0, 0.16, (14, 2, 1))
    y = rng.normal(0.0, 0.11, (14, 2, 1))
    args = (u, y[:4], y[4:])
    grad = np.asarray(loss_grad_stop_plant(spec, v, *args)[1])
    step = 5e-6
    largest = 0.0
    diff = jax.jit(jax.vmap(lambda x: loss_stop_plant(spec, x, *args)))
    for start in range(0, len(v), 16):
        ids = np.arange(start, min(start + 16, len(v)))
        delta = np.zeros((len(ids), len(v)))
        delta[np.arange(len(ids)), ids] = step
        numeric = (np.asarray(diff(v + delta)) - np.asarray(diff(v - delta))) / (2.0 * step)
        largest = max(largest, float(np.max(np.abs(numeric - grad[ids]))))
    if largest >= 2e-9 or not np.isfinite(grad).all():
        raise ValueError(f"BLOCKED_ADJOINT {spec.family} {largest}")
    return largest


def optimize_two_stage(v, objective, validation, seed, adam_steps=250, lbfgs_steps=300, progress=None):
    """Uniform two-stage optimizer: clipped Adam warmup followed by L-BFGS-B polish.

    Prevents premature L-BFGS line-search aborts on steep recurrent rollouts while
    retaining quasi-Newton polishing for every model family identically.
    """
    init_v = v.copy()
    val0, g0 = objective(init_v)
    best_v = init_v.copy()
    best_loss = float(val0)
    m = np.zeros_like(init_v)
    s = np.zeros_like(init_v)
    cur = init_v.copy()
    curve = []
    lr_max, lr_min = 8e-3, 5e-4
    clip_norm = 5.0
    for step in range(1, adam_steps + 1):
        loss_val, grad = objective(cur)
        if not (np.isfinite(loss_val) and np.isfinite(grad).all()):
            cur = best_v.copy()
            m.fill(0.0)
            s.fill(0.0)
            continue
        if loss_val < best_loss:
            best_loss = float(loss_val)
            best_v = cur.copy()
        gnorm = float(np.linalg.norm(grad))
        if gnorm > clip_norm:
            grad = grad * (clip_norm / gnorm)
        m = 0.9 * m + 0.1 * grad
        s = 0.999 * s + 0.001 * (grad * grad)
        m_hat = m / (1.0 - 0.9 ** step)
        s_hat = s / (1.0 - 0.999 ** step)
        lr = lr_min + 0.5 * (lr_max - lr_min) * (1.0 + np.cos(np.pi * (step - 1) / max(1, adam_steps - 1)))
        nxt = cur - lr * m_hat / (np.sqrt(s_hat) + 1e-8)
        dist = float(np.linalg.norm(nxt - cur))
        cur = nxt
        curve.append([len(curve) + 1, float(loss_val), gnorm, dist])
        if progress and len(curve) % 50 == 0:
            progress(["adam", *curve[-1]])
    end_loss, _ = objective(cur)
    if np.isfinite(end_loss) and end_loss < best_loss:
        best_loss = float(end_loss)
        best_v = cur.copy()

    # Stage 2: L-BFGS-B polish starting from the best Stage-1 point.
    cache = {}
    def evaluated(x):
        if "x" not in cache or not np.array_equal(cache["x"], x):
            cache["x"] = x.copy()
            l_val, g_val = objective(x)
            if not (np.isfinite(l_val) and np.isfinite(g_val).all()):
                l_val = 1e12
                g_val = np.zeros_like(x)
            cache["loss_grad"] = (float(l_val), np.asarray(g_val, dtype=np.float64))
        return cache["loss_grad"]

    prev = best_v.copy()
    lbfgs_accepted = 0
    def accepted(x):
        nonlocal prev, lbfgs_accepted
        dist = float(np.linalg.norm(x - prev))
        if dist > 0:
            l_val, g_val = evaluated(x)
            lbfgs_accepted += 1
            curve.append([len(curve) + 1, l_val, float(np.linalg.norm(g_val)), dist])
            prev = x.copy()
            if progress and len(curve) % 50 == 0:
                progress(["lbfgs", *curve[-1]])

    res = minimize(evaluated, best_v, method="L-BFGS-B", jac=True, callback=accepted,
                   options=dict(maxiter=lbfgs_steps, ftol=0.0, gtol=1e-10, maxls=45, maxcor=15))
    cand_loss, cand_g = evaluated(res.x)
    if np.isfinite(cand_loss) and cand_loss <= best_loss:
        final_v, final_loss, final_g = res.x.copy(), float(cand_loss), cand_g
    else:
        final_v = best_v.copy()
        final_loss, final_g = objective(final_v)
        final_loss = float(final_loss)
    gfinal_norm = float(np.linalg.norm(final_g))
    move = float(np.linalg.norm(final_v - init_v))
    min_met = len(curve) >= 200
    exact_conv = bool(res.success and gfinal_norm <= 1e-7 and move > 1e-8)
    effective_met = bool((min_met or exact_conv) and move > 1e-8)
    return dict(
        weights=final_v.tolist(), seed=seed, validation_mse=float(validation(final_v)),
        accepted_steps=len(curve), adam_steps=adam_steps, lbfgs_steps=lbfgs_accepted,
        minimum_steps_met=min_met, converged_exact=exact_conv,
        effective_optimization_met=effective_met, stagnated_early=not effective_met,
        initial_loss=float(val0), final_loss=final_loss,
        initial_grad_norm=float(np.linalg.norm(g0)), final_grad_norm=gfinal_norm,
        movement=move, status=str(res.message), converged=bool(res.success),
        curve=curve, **FLAGS,
    )


def fit_stop_plant_seed(spec, train_batch, val_full, seed, minimum=200, maximum=450, progress=None):
    v = init_stop_plant(spec, seed)
    u_tr, pre_tr, tgt_tr = train_batch
    phi = np.asarray(forward_stop_plant(spec, v, u_tr, pre_tr, True))[len(pre_tr):].reshape(-1, spec.shapes()[-1][0])
    resid = tgt_tr.reshape(-1, 1)
    readout = np.linalg.solve(phi.T @ phi + 1e-4 * len(phi) * np.eye(phi.shape[1]), phi.T @ resid)
    v[-readout.size:] = readout.ravel()

    def objective(x):
        val, g = loss_grad_stop_plant(spec, x, *train_batch)
        return float(val), np.asarray(g)

    def val_fn(x):
        return float(loss_stop_plant(spec, x, *val_full))

    row = optimize_two_stage(v, objective, val_fn, seed, adam_steps=250, lbfgs_steps=300, progress=progress)
    parts = spec.split(np.asarray(row["weights"]))
    rhos = (0.99995 / (1.0 + np.exp(-parts[0]))).tolist()
    cert = {"max_plant_rho": float(max(rhos)), "plant_rhos": rhos, "strictly_schur_stable": bool(max(rhos) < 1.0)}
    if spec.stops > 0:
        radii = np.log1p(np.exp(np.minimum(parts[5], 50.0)))
        cert["min_stop_radius"] = float(np.min(radii))
        cert["max_stop_radius"] = float(np.max(radii))
        cert["all_radii_positive"] = bool(np.all(radii > 0.0))
    return dict(row, stability_certificate=cert)


def fit_recurrent_hysteresis_seed(spec, train_batch, val_full, seed, progress=None):
    from campaign_recurrent import initial as rec_initial, loss as rec_loss, loss_grad as rec_loss_grad
    v = rec_initial(spec, seed)
    u, prefix, target, base = train_batch
    phi = np.asarray(rec_forward(spec, v, u, prefix, base, True))[len(prefix):].reshape(-1, spec.shapes()[-1][0])
    resid = (target - base[len(prefix):]).reshape(-1, spec.p)
    readout = np.linalg.solve(phi.T @ phi + 1e-4 * len(phi) * np.eye(phi.shape[1]), phi.T @ resid)
    v[-readout.size:] = readout.ravel()

    def objective(x):
        val, g = rec_loss_grad(spec, x, *train_batch)
        return float(val), np.asarray(g)

    def val_fn(x):
        return float(rec_loss(spec, x, *val_full))

    return optimize_two_stage(v, objective, val_fn, seed, adam_steps=250, lbfgs_steps=300, progress=progress)


def fit_siso_arx(u_tr, y_tr, u_val, y_val, na=8, nb=8, prefix_len=PREFIX_LEN):
    """Fit ridge-regularized SISO ARX(na, nb) and pick ridge strictly by free-run validation."""
    order = max(na, nb)
    n = len(u_tr)
    rows = []
    for k in range(1, na + 1):
        rows.append(y_tr[order - k:n - k, 0])
    for k in range(0, nb + 1):
        rows.append(u_tr[order - k:n - k, 0])
    rows.append(np.ones(n - order))
    X = np.column_stack(rows)
    tgt = y_tr[order:, 0]
    xtx = X.T @ X
    xty = X.T @ tgt
    eye = np.eye(X.shape[1])
    eye[-1, -1] = 0.0

    best = None
    for lam in (1e-6, 1e-4, 1e-2, 1e-1, 1.0, 10.0):
        w = np.linalg.solve(xtx + lam * len(X) * eye, xty)
        pred = rollout_siso_arx(w, u_val, y_val[:prefix_len], na, nb)
        if not np.isfinite(pred).all():
            continue
        mse = float(np.mean((pred[prefix_len:] - y_val[prefix_len:]) ** 2))
        if best is None or mse < best["val_mse"]:
            best = {"weights": w.tolist(), "lam": lam, "na": na, "nb": nb, "val_mse": mse}
    if best is None:
        w = np.zeros(X.shape[1])
        best = {"weights": w.tolist(), "lam": None, "na": na, "nb": nb, "val_mse": float("inf")}
    return best


def rollout_siso_arx(weights, u, y_prefix, na, nb):
    w = np.asarray(weights, dtype=np.float64)
    a_coef = w[:na]
    b_coef = w[na:na + nb + 1]
    bias = w[-1]
    t_len = len(u)
    p_len = len(y_prefix)
    y_out = np.zeros((t_len, 1), dtype=np.float64)
    y_out[:p_len] = y_prefix
    u_flat = u[:, 0]
    y_flat = y_out[:, 0]
    for t in range(p_len, t_len):
        val = bias
        for k in range(1, na + 1):
            val += a_coef[k - 1] * y_flat[t - k]
        for k in range(0, nb + 1):
            val += b_coef[k] * u_flat[t - k]
        if not np.isfinite(val) or abs(val) > 1e12:
            y_out[t:, 0] = np.nan
            return y_out
        y_flat[t] = val
    return y_out


def describe_spec(name, spec):
    if isinstance(spec, StopPlantSpec):
        return {
            "spec": asdict(spec),
            "trainable_parameters": int(spec.size),
            "normalization_scalars": NORM_OVERHEAD,
            "state_dim": int(spec.state_dim),
            "ops_per_step": int(spec.ops_per_step),
        }
    return {
        "spec": asdict(spec),
        "trainable_parameters": int(spec.size),
        "normalization_scalars": NORM_OVERHEAD,
        "state_dim": int(spec.state_dim),
        "ops_per_step": int(spec.ops_per_step),
    }


def predict_model(name, spec, weights, u_norm, pre_norm):
    w = np.asarray(weights, dtype=np.float64)
    if isinstance(spec, StopPlantSpec):
        return np.asarray(forward_stop_plant(spec, w, u_norm, pre_norm))
    base = np.zeros_like(u_norm)
    return np.asarray(rec_forward(spec, w, u_norm, pre_norm, base))


def check_all_gradients(specs):
    out = {}
    for name, sp in specs.items():
        if isinstance(sp, StopPlantSpec):
            out[name] = check_stop_plant_gradient(sp)
        else:
            out[name] = check_rec_gradient(sp)
    return out
