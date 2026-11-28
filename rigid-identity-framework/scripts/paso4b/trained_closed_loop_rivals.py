"""NumPy closed-loop state-space rivals with an analytic, free-rollout adjoint."""

from dataclasses import dataclass
import math
import os

# Pin before importing NumPy, including when invoked as a stand-alone runner.
os.environ["OPENBLAS_NUM_THREADS"] = "1"
import numpy as np

from retrospective_models import digest_arrays


FLAGS = {"external_support_certified": False, "external_holdout_used": False}
FAMILIES = ("R1", "R2", "R3")
SEEDS = (101, 271, 911)
RATES = (0.0003, 0.001, 0.003)
BUDGET = {"cubespec": 1612, "gvt": 226}
WIDTHS = {"cubespec": (6, 2, 4), "gvt": (3, 1, 2)}
NO_ADVANTAGE = "NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL"
DESCRIPTIVE = "DESCRIPTIVE_ADVANTAGE_VS_TRAINED_CLOSED_LOOP_RIVALS"
MATCHES = "RIVAL_MATCHES_OR_EXCEEDS_QICN"
WEAK = "BLOCKED_WEAK_MEMORY_RIVAL"
LEAK = "BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING"
STABILITY = "BLOCKED_MEMORY_RIVAL_STABILITY"
OVER_BUDGET = "BLOCKED_MEMORY_RIVAL_BUDGET"


class Blocked(ValueError):
    def __init__(self, reason, detail=None):
        super().__init__(reason)
        self.reason = reason
        self.detail = detail


def require(ok, reason, detail=None):
    if not ok:
        raise Blocked(reason, detail)


def assert_partition(admitted, training, validation, holdout):
    groups = [set(ids) for ids in (admitted, training, validation, holdout)]
    full, fit, tuning, scored = groups
    require(all(len(ids) == len(group) for ids, group in zip(
        (admitted, training, validation, holdout), groups, strict=True
    )) and bool(fit) and bool(tuning) and not (fit & tuning or full & scored)
        and fit | tuning == full, LEAK)


def sigmoid(value):
    exp = np.exp(-np.abs(value))
    return np.where(value >= 0, 1 / (1 + exp), exp / (1 + exp))


def norm(weights):
    return math.sqrt(math.fsum(float(np.vdot(w, w)) for w in weights.values()))


def fit_digest(weights):
    return digest_arrays([weights[name] for name in sorted(weights)])


def load_weights(record):
    return {key: np.asarray(value, dtype=np.float64) for key, value in record["weights"].items()}


def initialized(family, inputs, outputs, width, seed):
    rng = np.random.default_rng(seed)
    d = inputs + outputs
    retention = (0.25, 0.75, 0.98)[SEEDS.index(seed)]
    logits = math.log(retention / (1 - retention)) + np.linspace(-0.45, 0.45, width)
    draw = lambda *shape: rng.normal(0, 0.16 / math.sqrt(shape[0]), shape)
    output_features = 3 * width if family == "R3" else width
    weights = {"V": draw(output_features, inputs) * 0.10, "bo": np.zeros(inputs)}
    if family == "R3":
        weights |= {"Ly": np.zeros((outputs, inputs)), "lu": np.zeros(inputs)}
    else:
        weights["L"] = np.zeros((d, inputs))
    if family == "R2":
        for label in ("z", "r", "c"):
            weights["W" + label] = draw(d, width)
            weights["U" + label] = draw(width, width)
            weights["b" + label] = -logits.copy() if label == "z" else np.zeros(width)
    else:
        weights |= {"theta": logits, "W": draw(d, width), "b": np.zeros(width)}
        if family == "R3":
            weights["k"] = draw(width)
    return weights


def recurrent_keys(family):
    if family == "R2":
        return ("Wz", "Uz", "bz", "Wr", "Ur", "br", "Uc")
    return ("theta", "k") if family == "R3" else ("theta",)


def step(family, weights, hidden, d):
    if family == "R2":
        z = sigmoid(d @ weights["Wz"] + hidden @ weights["Uz"] + weights["bz"])
        r = sigmoid(d @ weights["Wr"] + hidden @ weights["Ur"] + weights["br"])
        candidate = np.tanh(d @ weights["Wc"] + (r * hidden) @ weights["Uc"] + weights["bc"])
        h = (1 - z) * hidden + z * candidate
        memory = (z, r, candidate)
    else:
        a = sigmoid(weights["theta"])
        activation = d @ weights["W"] + weights["b"]
        if family == "R3":
            activation += hidden * weights["k"]
        candidate = np.tanh(activation)
        h = a * hidden + (1 - a) * candidate
        memory = (a, candidate)
    if family == "R3":
        p = weights["Ly"].shape[0]
        dy, du = d[:, :p], d[:, p:]
        mean = du.mean(axis=1, keepdims=True)
        features = np.concatenate((h, h**3, h * mean), axis=1)
        out = features @ weights["V"] + dy @ weights["Ly"] + du * weights["lu"] + weights["bo"]
        readout = (features, mean)
    else:
        out = h @ weights["V"] + d @ weights["L"] + weights["bo"]
        readout = ()
    f = np.tanh(out)
    return h, f, (hidden, d, h, f, memory, readout)


def step_adjoint(family, w, tape, hidden_bar, f_bar, grad):
    prior, d, h, f, mem, readout = tape
    g = f_bar * (1 - f**2)
    grad["bo"] += g.sum(axis=0)
    if family == "R3":
        p = w["Ly"].shape[0]
        features, drive_mean = readout
        grad["V"] += features.T @ g
        grad["Ly"] += d[:, :p].T @ g
        grad["lu"] += (d[:, p:] * g).sum(axis=0)
        v0, v1, v2 = np.split(g @ w["V"].T, 3, axis=1)
        hidden_bar = hidden_bar + v0 + 3 * h**2 * v1 + drive_mean * v2
        input_bar = np.concatenate((g @ w["Ly"].T, g * w["lu"]
                                    + (v2 * h).sum(axis=1, keepdims=True) / len(w["lu"])), axis=1)
    else:
        grad["V"] += h.T @ g
        grad["L"] += d.T @ g
        hidden_bar = hidden_bar + g @ w["V"].T
        input_bar = g @ w["L"].T
    if family == "R2":
        z, r, c = mem
        delta_c = hidden_bar * z * (1 - c**2)
        from_candidate = delta_c @ w["Uc"].T
        delta_r = from_candidate * prior * r * (1 - r)
        delta_z = hidden_bar * (c - prior) * z * (1 - z)
        prior_bar = hidden_bar * (1 - z) + from_candidate * r
        for label, delta, recurrent in (("z", delta_z, prior), ("r", delta_r, prior),
                                        ("c", delta_c, r * prior)):
            grad["W" + label] += d.T @ delta
            grad["U" + label] += recurrent.T @ delta
            grad["b" + label] += delta.sum(axis=0)
            input_bar += delta @ w["W" + label].T
        return prior_bar + delta_z @ w["Uz"].T + delta_r @ w["Ur"].T, input_bar

    a, c = mem
    grad["theta"] += (hidden_bar * (prior - c) * a * (1 - a)).sum(axis=0)
    back = hidden_bar * (1 - a) * (1 - c**2)
    grad["W"] += d.T @ back
    grad["b"] += back.sum(axis=0)
    prior_bar = hidden_bar * a
    if family == "R3":
        grad["k"] += (back * prior).sum(axis=0)
        prior_bar = prior_bar + back * w["k"]
    return prior_bar, input_bar + back @ w["W"].T


@dataclass(frozen=True)
class Plant:
    a: np.ndarray
    b: np.ndarray
    c: np.ndarray
    d: np.ndarray
    sy: float
    su: float
    q_lyapunov: float
    y_map: np.ndarray
    u_map: np.ndarray

    @classmethod
    def prepare(cls, physical, sy, su, n_init):
        a, b, c, d = (np.asarray(physical[name], dtype=np.float64) for name in ("A", "B", "C", "D"))
        contract = physical["contraction"]
        q = contract.get("q_lyapunov", contract.get("q", 1))
        require(q is not None and 0 <= q < 1 and contract["strictly_contractive"]
                and sy > 0 and su > 0 and n_init >= 1, STABILITY)
        powers = [np.eye(a.shape[0])]
        for _ in range(n_init):
            powers.append(powers[-1] @ a)
        obs = np.concatenate([c @ power for power in powers[:-1]], axis=0)
        y_map = powers[-1] @ np.linalg.solve(obs.T @ obs + 1e-10 * np.eye(a.shape[0]), obs.T)
        kernels = [d] + [c @ power @ b for power in powers[:-1]]
        u_map = []
        for t in range(n_init):
            markov = np.concatenate([np.zeros_like(d)] * t + kernels[:n_init - t], axis=0)
            u_map.append(powers[n_init - 1 - t] @ b - y_map @ markov)
        require(np.isfinite(y_map).all() and np.isfinite(u_map).all(), STABILITY)
        return cls(a, b, c, d, float(sy), float(su), float(q), y_map, np.asarray(u_map))

    @property
    def prefix_count(self):
        return len(self.u_map)

    @property
    def channel_counts(self):
        return self.b.shape[1], self.c.shape[0]

    def corrected_count(self, weights, limit):
        count = sum(a.size for a in (self.a, self.b, self.c, self.d)) + 2 + sum(w.size for w in weights.values())
        require(count <= limit, OVER_BUDGET, {"allowed": limit, "received": count})
        return int(count)


def rollout(plant, family, weights, inputs, observed_prefix, derivative=False):
    """The output argument is exactly the prefix, never a trajectory plus cutoff."""
    q, p = plant.channel_counts
    n = plant.prefix_count
    require(inputs.ndim == 3 and inputs.shape[-1] == q and len(inputs) > n
            and observed_prefix.shape == (n, inputs.shape[1], p), LEAK)
    require(np.isfinite(inputs).all() and np.isfinite(observed_prefix).all()
            and all(np.isfinite(w).all() for w in weights.values()), STABILITY)
    hidden = np.zeros((inputs.shape[1], len(weights["V"]) // (3 if family == "R3" else 1)))
    x = observed_prefix.transpose(1, 0, 2).reshape(inputs.shape[1], -1) @ plant.y_map.T
    saved = []
    scale = 2 * plant.su
    # The archived convention uses zero feedback at sample zero.
    x += inputs[0] @ plant.u_map[0].T
    for t in range(1, n):
        d = np.concatenate((observed_prefix[t - 1] / plant.sy, inputs[t] / plant.su), axis=1)
        hidden, f, tape = step(family, weights, hidden, d)
        x += (inputs[t] + scale * f) @ plant.u_map[t].T
        if derivative:
            saved.append(tape)
    estimate = np.empty((len(inputs) - n, inputs.shape[1], p))
    y = observed_prefix[-1]
    max_state = float(np.max(np.abs(x)))
    max_memory = float(np.max(np.abs(hidden)))
    max_feedback = 0.0
    for t in range(n, len(inputs)):
        d = np.concatenate((y / plant.sy, inputs[t] / plant.su), axis=1)
        hidden, f, tape = step(family, weights, hidden, d)
        total = inputs[t] + scale * f
        y = x @ plant.c.T + total @ plant.d.T
        x = x @ plant.a.T + total @ plant.b.T
        estimate[t - n] = y
        if derivative:
            saved.append(tape)
        else:
            max_state = max(max_state, float(np.max(np.abs(x))))
            max_memory = max(max_memory, float(np.max(np.abs(hidden))))
            max_feedback = max(max_feedback, float(np.max(np.abs(scale * f))))
    require(np.isfinite(estimate).all() and np.isfinite(x).all() and np.isfinite(hidden).all()
            and max_memory <= 1 + 1e-12 and max_feedback <= scale * (1 + 1e-12), STABILITY)
    evidence = {"steps": len(estimate), "max_abs_state": max_state, "max_abs_memory": max_memory,
                "max_abs_feedback": max_feedback, "max_abs_output": float(np.max(np.abs(estimate))),
                "bounded_feedback_cap": scale, "plant_q_lyapunov": plant.q_lyapunov,
                "certificate": "LYAPUNOV_PLANT_AND_BOUNDED_NONLINEAR_FEEDBACK"}
    return estimate, saved, evidence


def objective(plant, family, weights, inputs, prefix, target, derivative):
    predicted, tape, _ = rollout(plant, family, weights, inputs, prefix, derivative)
    residual = (predicted - target) / plant.sy
    loss = float(np.mean(residual**2))
    if not derivative:
        return loss
    dy = (2 / (residual.size * plant.sy)) * residual
    dx = np.zeros((inputs.shape[1], plant.a.shape[0]))
    dh = np.zeros_like(tape[-1][0])
    grad = {name: np.zeros_like(w) for name, w in weights.items()}
    _, p = plant.channel_counts
    n = plant.prefix_count
    for t in range(len(inputs) - 1, 0, -1):
        if t >= n:
            y_bar = dy[t - n]
            v_bar = dx @ plant.b + y_bar @ plant.d
            dx = dx @ plant.a + y_bar @ plant.c
        else:
            v_bar = dx @ plant.u_map[t]
        dh, d_bar = step_adjoint(family, weights, tape[t - 1], dh, 2 * plant.su * v_bar, grad)
        if t > n:
            dy[t - n - 1] += d_bar[:, :p] / plant.sy
    return loss, grad


def window_batch(u, y, n_init, horizon, rng=None):
    width = min(horizon, min(len(row) - n_init for row in u))
    require(width >= 2 and len(u) == len(y), LEAK)
    length = width + n_init
    batch = []
    for drive, output in zip(u, y, strict=True):
        span = len(drive) - length
        starts = rng.integers(0, span + 1, size=2) if rng is not None else (0, 3 * span // 8, 3 * span // 4)
        for start in starts:
            batch.append((drive[start:start + length], output[start:start + n_init], output[start + n_init:start + length]))
    return tuple(np.stack(rows, axis=1) for rows in zip(*batch, strict=True))


def fit_grid(initialize, train, validate, adjust, keys, min_epochs=12, max_epochs=60):
    """Multi-start Adam selected strictly by the internal validation objective."""
    attempts = []
    candidates = []

    def optimize(seed, rate, epochs, train_step, assess):
        w = initialize(seed)
        start = {k: v.copy() for k, v in w.items()}
        moments = {k: np.zeros_like(v) for k, v in w.items()}
        squares = {k: np.zeros_like(v) for k, v in w.items()}
        curve = []
        first = assess(w) if assess else None
        best, best_epoch, best_w = (math.inf if first is None else first), 0, None
        rng = np.random.default_rng(seed + 2_000_003)
        for epoch in range(1, epochs + 1):
            loss, grad, same_window = train_step(w, epoch, rng)
            for name in w:
                grad[name] += 2e-6 * w[name]
            grad_norm = norm(grad)
            require(math.isfinite(loss) and math.isfinite(grad_norm), STABILITY)
            factor = min(1, 2 / max(grad_norm, 1e-30))
            direction = {}
            for name, param in w.items():
                g = grad[name] * factor
                moments[name] = 0.9 * moments[name] + 0.1 * g
                squares[name] = 0.999 * squares[name] + 0.001 * g**2
                direction[name] = (moments[name] / (1 - 0.9**epoch)) / (
                    np.sqrt(squares[name] / (1 - 0.999**epoch)) + 1e-8
                )
            if math.fsum(float(np.vdot(grad[k], direction[k])) for k in w) <= 0:
                direction = {k: g / max(grad_norm, 1e-30) for k, g in grad.items()}
            initial_objective = loss + 1e-6 * norm(w)**2
            final_objective, accepted_scale = initial_objective, 0.0
            backtracks = 0
            for retry in range(9):
                scale = 2.0 ** -retry
                proposed = {k: v - rate * scale * direction[k] for k, v in w.items()}
                trial = same_window(proposed) + 1e-6 * norm(proposed)**2
                if trial < initial_objective:
                    w = proposed
                    final_objective, accepted_scale = trial, scale
                    break
                backtracks += 1
            val = assess(w) if assess and epoch % 2 == 0 else None
            curve.append({"epoch": epoch, "train_loss": loss, "internal_validation_loss": val,
                          "gradient_norm": grad_norm, "penalized_before": initial_objective,
                          "penalized_after": final_objective, "step_scale": accepted_scale,
                          "backtracks": backtracks})
            if val is not None and epoch >= min_epochs and val < best:
                best, best_epoch, best_w = val, epoch, {k: v.copy() for k, v in w.items()}
            if assess and epoch - max(min_epochs, best_epoch) >= 12:
                break
        return w, start, curve, first, best, best_epoch, best_w

    for rate in RATES:
        for seed in SEEDS:
            _, initial, curve, first, best, chosen, w = optimize(seed, rate, max_epochs, train, validate)
            movement = norm({key: w[key] - initial[key] for key in keys}) if w else 0.0
            attempts.append({"seed": seed, "learning_rate": rate, "curve": curve, "initial_validation_loss": first,
                             "best_validation_loss": best, "best_epoch": chosen,
                             "recurrent_parameter_displacement": movement})
            if chosen and first - best > 1e-10 and movement > 1e-8:
                candidates.append((best, rate, seed, chosen))
    require(bool(candidates), WEAK, {"attempts": attempts})
    best, rate, seed, chosen = min(candidates)
    w, initial, refit, _, _, _, _ = optimize(seed, rate, chosen, adjust, None)
    movement = norm({key: w[key] - initial[key] for key in keys})
    final_loss, final_grad, _ = adjust(w, chosen, np.random.default_rng(seed + 17))
    final_norm = norm({name: final_grad[name] + 2e-6 * param for name, param in w.items()})
    require(movement > 1e-8 and math.isfinite(final_loss) and math.isfinite(final_norm),
            WEAK, {"recurrent_parameter_displacement": movement})
    return w, {"seed": seed, "learning_rate": rate, "epochs": chosen, "optimizer_steps": chosen,
               "accepted_optimizer_steps": sum(row["step_scale"] > 0 for row in refit),
               "initial_weights_sha256": fit_digest(initial), "internal_validation_loss": best,
               "final_training_loss": final_loss, "final_gradient_norm": final_norm,
               "recurrent_parameter_displacement": movement,
               "attempts": attempts, "refit": refit}


def fit_family(case, family, fit_names, split_data, full_data):
    select_plant, tu, ty, vu, vy = split_data
    final_plant, fu, fy = full_data
    q, p = final_plant.channel_counts
    width = WIDTHS[case][FAMILIES.index(family)]
    n_init = final_plant.prefix_count

    def init(seed):
        return initialized(family, q, p, width, seed)

    def train_for(plant, u, y):
        def call(w, epoch, rng):
            horizon = (64, 128, 256)[(epoch - 1) % 3]
            batch = window_batch(u, y, n_init, horizon, rng)
            value, gradient = objective(plant, family, w, *batch, derivative=True)
            return value, gradient, lambda updated: objective(plant, family, updated, *batch, derivative=False)
        return call

    fixed = window_batch(vu, vy, n_init, 512)
    def validation(w):
        return objective(select_plant, family, w, *fixed, derivative=False)

    count = final_plant.corrected_count(init(SEEDS[0]), BUDGET[case])
    weights, receipt = fit_grid(init, train_for(select_plant, tu, ty), validation,
                                train_for(final_plant, fu, fy), recurrent_keys(family))
    first = init(receipt["seed"])
    path_weights = {"R1": ("W", "L"), "R2": ("Wz", "Wr", "Wc", "L"), "R3": ("W", "Ly")}
    feedback_movement = norm({key: (weights[key] - first[key])[:p] for key in path_weights[family]})
    require(feedback_movement > 1e-8, WEAK, {"predicted_output_path_displacement": feedback_movement})
    receipt["predicted_output_path_displacement"] = feedback_movement
    _, _, evidence = rollout(final_plant, family, weights, *fixed[:2])
    digest = digest_arrays([final_plant.a, final_plant.b, final_plant.c, final_plant.d,
                            [final_plant.sy, final_plant.su], *[weights[k] for k in sorted(weights)]])
    return {"family": family, "param_count": count, "channels": {"input": q, "output": p},
            "state_dim": final_plant.a.shape[0] + width + p, "training_ids_sha256": fit_names,
            "scales": [final_plant.sy, final_plant.su], "weights": {k: v.tolist() for k, v in weights.items()},
            "fit_sha256": digest, "training": receipt, "pre_holdout_stability": evidence, **FLAGS}
