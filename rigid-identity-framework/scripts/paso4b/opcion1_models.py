"""Six-state civil-bench predictors and their discrete free-rollout adjoint."""

from collections import defaultdict
from dataclasses import dataclass
import math
import os

os.environ["OPENBLAS_NUM_THREADS"] = "1"
import numpy as np

from memory_rivals import cell
from trained_closed_loop_rivals import Blocked, require, sigmoid


Q = "QICN"
L = "R_leaky_free"
G = "R_gru_closed"
G_SENSOR = "GRU_WITH_PREVIOUS_SENSOR"
C = "R_gated_contractive"
H = "R_gated_homotopy"
RIVALS = (L, G, C, H)
PRIMARY = (L, G, C)
MODEL_NAMES = (Q, *RIVALS)
SMOOTH = 0.003
RADIUS = 0.125
CAP = 0.985
BUDGET_FAIL = "BLOCKED_MEMORY_RIVAL_BUDGET"
WEAK = "BLOCKED_WEAK_MEMORY_RIVAL"
FLAGS = {"evidence_label": "synthetic_dry_run", "external_holdout_used": False,
         "external_support_certified": False}
READ_WIDTH = {Q: 9, L: 4, G: 3, G_SENSOR: 3, C: 6, H: 6}
REC_WIDTH = {name: 9 - size for name, size in READ_WIDTH.items()}
# Conservative scalar counts, including stable sigmoid arithmetic, readout
# feedback, both state channels and the shared linear plant.
COST = {Q: (80, 8, 0), L: (140, 8, 4), G: (170, 8, 6), G_SENSOR: (175, 8, 6),
        C: (180, 8, 10), H: (160, 8, 7)}
SEEDS = (101, 271, 911)


@dataclass(frozen=True)
class Batch:
    ids: tuple
    initial: np.ndarray
    drive: np.ndarray
    window: np.ndarray
    target: np.ndarray | None


def batches(rows, *, targets=False):
    by_length = defaultdict(list)
    for row in rows:
        by_length[len(row["drive"])].append(row)
    result = []
    for length, group in sorted(by_length.items()):
        drive = np.swapaxes(np.asarray([r["drive"] for r in group], dtype=np.float64), 0, 1)
        initial = np.asarray([r["initial"] for r in group], dtype=np.float64)
        window = np.asarray(group[0]["window"], dtype=np.int64)
        require(drive.shape == (length, len(group), 2) and initial.shape == (len(group), 6)
                and window.shape == (12,) and np.all((window >= 0) & (window < length))
                and all(np.array_equal(row["window"], window) for row in group),
                "BLOCKED_PROTOCOL_DESIGN")
        result.append(Batch(tuple(r["id"] for r in group), initial, drive, window,
                            np.array([r["values"] for r in group], dtype=np.float64) if targets else None))
    return result


def read_features(name, x, m, p, u):
    ones = np.ones(len(x))
    if name == Q:
        return np.column_stack((ones, x, m, p, u))
    if name in (G, G_SENSOR):
        return np.column_stack((ones, m))
    if name == L:
        return np.column_stack((ones, x.mean(axis=1), m))
    return np.column_stack((ones, x, m, u.mean(axis=1)))


def read_adjoint(name, w, bar):
    if name in (G, G_SENSOR):
        return np.zeros((len(bar), 2)), bar[:, None] * w[1:3]
    if name == L:
        return np.repeat((0.5 * w[1] * bar)[:, None], 2, axis=1), bar[:, None] * w[2:4]
    return bar[:, None] * w[1:3], bar[:, None] * w[3:5]


def proof_budget(name, weights):
    a, c, n = COST[name]
    require(np.shape(weights) == (9,) and a <= 256 and c <= 16 and n <= 32, BUDGET_FAIL,
            {"actual_parameters": int(np.size(weights)), "allowed_parameters": 9})
    return {"param_count": 9, "state_dim": 6, "channels": [2, 1], "arithmetic_upper": a,
            "comparison_upper": c, "nonlinear_evaluation_upper": n}


def gated_metadata(name, w):
    alpha = sigmoid(w[:2]) * (CAP if name == C else 1.0)
    if name == L:
        return alpha, None, None
    if name == H:
        return alpha, float(w[2]), None
    magnitudes = np.sqrt(w[6:8]**2 + 1e-8)
    denom = RADIUS * np.sum(magnitudes) + 0.0001
    beta = 0.004 * np.tanh(w[2]) / denom
    return alpha, float(beta), (magnitudes, denom)


def truth_weights(regime):
    if regime == "S":
        return Q, np.array([0.5, 0, 0, 1.42, 0.82, 0, 0, 0, 0])
    if regime == "C1":
        theta = math.log(0.98 / (CAP - 0.98))
        return C, np.array([theta, theta, 0.0, 0.5, 0, 0, 1.42, 0.82, 0])
    require(regime == "C2", "BLOCKED_PROTOCOL_REGIME")
    return G, np.array([-5.8, 6.9, 0.7, 0.75, 1.65, 0.72, 0.5, 1.42, 0.82])


def update(name, w, x, m, p, y, u, meta):
    if name == Q:
        return np.clip(m + y - p, -RADIUS, RADIUS), ()
    if name == G_SENSOR:
        q, s = y / 0.25, u / 0.20
        current, previous = q + s, p / 0.25 + s
        drive = w[3] * current + w[4] * previous
        power = q**2 + s**2
        z = sigmoid(w[0] + w[1] * power)
        reset = sigmoid(w[2] + drive + m / RADIUS)
        candidate = np.tanh(drive + w[5] * reset * m / RADIUS)
        return (1 - z) * m + z * RADIUS * candidate, (q, current, previous, power, z, reset, candidate)
    if name == G:
        q, s = y / 0.25, u / 0.20
        drive = q + s
        power = q**2 + s**2
        z = sigmoid(w[0] + w[1] * power)
        reset_input = drive + m / RADIUS
        reset = sigmoid(w[2] + w[3] * reset_input)
        candidate = np.tanh(w[4] * drive + w[5] * reset * m / RADIUS)
        return (1 - z) * m + z * RADIUS * candidate, (q, drive, power, z, reset_input, reset, candidate)
    alpha, beta, _ = meta
    pre = read_features(name, x, m, p, u)
    midpoint = pre @ w[REC_WIDTH[name]:] - 0.5
    if name == L:
        yin, uin = y / 0.25, u / 0.20
        candidate = np.tanh(w[2] * yin + w[3] * uin + w[4] * midpoint[:, None])
        return alpha * m + (1 - alpha) * RADIUS * candidate, (pre, midpoint, yin, uin, candidate)
    correction = np.tanh(beta * midpoint)
    v = alpha * m + y - p + RADIUS * correction[:, None]
    lo, hi = (v + RADIUS) / SMOOTH, (v - RADIUS) / SMOOTH
    m1 = SMOOTH * (np.logaddexp(0, lo) - np.logaddexp(0, hi)) - RADIUS
    return m1, (pre, midpoint, correction, lo, hi)


def memory_adjoint(name, w, m, tape, bar, grad, meta):
    """Pull back through the learned recurrence at one fixed time step."""
    read = w[REC_WIDTH[name]:]
    zero = np.zeros_like(m)
    if name == G_SENSOR:
        q, current, previous, power, z, reset, cand = tape
        gate = bar * (RADIUS * cand - m) * z * (1 - z)
        candidate = bar * z * RADIUS * (1 - cand**2)
        reset_bar = candidate * w[5] * m / RADIUS * reset * (1 - reset)
        drive_bar = candidate + reset_bar
        grad[:6] += [gate.sum(), np.sum(gate * power), reset_bar.sum(),
                     np.sum(drive_bar * current), np.sum(drive_bar * previous),
                     np.sum(candidate * reset * m / RADIUS)]
        dy = (2 * w[1] * q * gate + w[3] * drive_bar) / 0.25
        dp = w[4] * drive_bar / 0.25
        dm = bar * (1 - z) + (w[5] * candidate * reset + reset_bar) / RADIUS
        return zero, dm, dp, dy
    if name == G:
        q, drive, power, z, reset_input, reset, cand = tape
        gate = bar * (RADIUS * cand - m) * z * (1 - z)
        candidate = bar * z * RADIUS * (1 - cand**2)
        reset_bar = candidate * w[5] * m / RADIUS * reset * (1 - reset)
        grad[:6] += [gate.sum(), np.sum(gate * power), reset_bar.sum(), np.sum(reset_bar * reset_input),
                     np.sum(candidate * drive), np.sum(candidate * reset * m / RADIUS)]
        dy = (2 * w[1] * q * gate + w[4] * candidate + w[3] * reset_bar) / 0.25
        dm = bar * (1 - z) + (w[5] * candidate * reset + w[3] * reset_bar) / RADIUS
        return zero, dm, zero, dy
    alpha, beta, extras = meta
    theta_grad = alpha * (1 - alpha / (CAP if name == C else 1.0))
    if name == L:
        pre, midpoint, yin, uin, cand = tape
        inner = bar * (1 - alpha) * RADIUS * (1 - cand**2)
        grad[:2] += theta_grad * np.sum(bar * (m - RADIUS * cand), axis=0)
        grad[2:5] += [np.sum(inner * yin), np.sum(inner * uin), np.sum(inner * midpoint[:, None])]
        aux = w[4] * inner.sum(axis=1)
        grad[5:] += pre.T @ aux
        dx, dm = read_adjoint(name, read, aux)
        return dx, dm + alpha * bar, zero, inner * w[2] / 0.25
    pre, midpoint, correction, lo, hi = tape
    bounded = bar * (sigmoid(lo) - sigmoid(hi))
    grad[:2] += theta_grad * np.sum(bounded * m, axis=0)
    shared = RADIUS * bounded.sum(axis=1) * (1 - correction**2)
    beta_bar = shared @ midpoint
    if name == C:
        magnitudes, denom = extras
        grad[2] += beta_bar * 0.004 * (1 - np.tanh(w[2])**2) / denom
        grad[6:8] -= beta_bar * beta * RADIUS * w[6:8] / (denom * magnitudes)
    else:
        grad[2] += beta_bar
    aux = beta * shared
    grad[3:] += pre.T @ aux
    dx, dm = read_adjoint(name, read, aux)
    return dx, dm + alpha * bounded, -bounded, bounded


def rollout(plant, name, weights, batch, *, tape=False, physical=False):
    proof_budget(name, weights)
    x, m, p = np.split(batch.initial, 3, axis=1)
    meta = gated_metadata(name, weights) if name in (L, C, H) else None
    r = weights[REC_WIDTH[name]:]
    slots = defaultdict(list)
    for col, t in enumerate(batch.window):
        slots[int(t)].append(col)
    values = np.empty((len(x), 12))
    features = np.empty((len(x), 12, len(r)))
    book = []
    trace_x, trace_y, trace_m, trace_signal = [], [], [], []
    for t, u in enumerate(batch.drive):
        y = x @ plant.c.T
        m1, memory = update(name, weights, x, m, p, y, u, meta)
        cols = slots.get(t)
        if cols or physical:
            feat = read_features(name, x, m1, p, u)
            out = feat @ r
            if cols:
                features[:, cols] = feat[:, None, :]
                values[:, cols] = out[:, None]
            if physical:
                trace_x.append(x)
                trace_y.append(y)
                trace_m.append(m1)
                trace_signal.append(out)
        if tape:
            book.append((m, memory))
        x = x @ plant.a.T + u @ plant.b.T + m1 @ plant.w.T
        p, m = y, m1
    traces = (np.asarray(trace_x), np.asarray(trace_y), np.asarray(trace_m), np.asarray(trace_signal)) if physical else None
    return values, features, book, slots, meta, traces


def objective(plant, name, weights, packed, derivative=False, short_weight=1):
    squared = 0.0
    grad = np.zeros_like(weights)
    count = sum(batch.target.size * (short_weight if len(batch.drive) == 20 else 1) for batch in packed)
    for batch in packed:
        factor = short_weight if len(batch.drive) == 20 else 1
        y, features, book, slots, meta, _ = rollout(plant, name, weights, batch, tape=derivative)
        dy = y - batch.target
        squared += factor * np.sum(dy**2)
        if not derivative:
            continue
        weights_read = weights[REC_WIDTH[name]:]
        dx, dm, dp = (np.zeros((len(batch.initial), 2)) for _ in range(3))
        for t in range(len(batch.drive) - 1, -1, -1):
            new_bar = dx @ plant.w + dm
            prior_x = dx @ plant.a
            cols = slots.get(t)
            if cols:
                d = 2 * factor * dy[:, cols] / count
                grad[REC_WIDTH[name]:] += np.einsum("bic,bi->c", features[:, cols], d)
                read_x, read_m = read_adjoint(name, weights_read, d.sum(axis=1))
                prior_x += read_x
                new_bar += read_m
            memory_x, dm, prior_p, sensor = memory_adjoint(name, weights, *book[t], new_bar, grad, meta)
            dx = prior_x + memory_x + (dp + sensor) @ plant.c
            dp = prior_p
    return (float(squared / count), grad) if derivative else float(squared / count)


def ridge(features, target, ridge_value=1e-6):
    matrix = features.reshape(-1, features.shape[-1])
    penalty = np.diag([0.] + [ridge_value] * (matrix.shape[-1] - 1))
    return np.linalg.solve(matrix.T @ matrix + penalty, matrix.T @ target.reshape(-1))


def initialize(plant, name, seed, packed, short_weight=1, cap_start=0.98499):
    idx = SEEDS.index(seed)
    rng = np.random.default_rng(seed)
    rate = (0.94, 0.98, 0.9995)[idx]
    if name == C:
        rate = min(rate, cap_start)
    p = rate / (CAP if name == C else 1.0)
    logits = np.repeat(math.log(p / (1 - p)), 2) + rng.normal(0, 0.04, 2)
    if name == Q:
        heads = []
    elif name == G_SENSOR:
        admissions = ((-5.6, 6.6, .55, 1.25, 0., .70), (-5.6, 6.4, 1.1, 4.5, -4.5, 1.18),
                      (-7.5, 9.9, 1.6, 5., -5., 1.25))
        heads = np.array(admissions[idx]) + rng.normal(0, 0.05, 6)
    elif name == G:
        heads = np.array([(-4.5, -5.8, -8.1)[idx], 6.5, 0.55, 0.65, 1.25, 0.7])
        heads += rng.normal(0, 0.05, len(heads))
    elif name == L:
        heads = np.r_[logits, [0.9, 1.05, 0.0]]
    else:
        heads = np.r_[logits, 0.]
    w = np.r_[heads, np.zeros(READ_WIDTH[name])]
    factors = [math.sqrt(short_weight) if len(batch.drive) == 20 else 1. for batch in packed]
    design = np.concatenate([factor * rollout(plant, name, w, batch)[1]
                             for factor, batch in zip(factors, packed, strict=True)])
    w[REC_WIDTH[name]:] = ridge(design, np.concatenate([factor * row.target
                                                       for factor, row in zip(factors, packed, strict=True)]))
    return w


def gradient_check(plant):
    rng = np.random.default_rng(812)
    n = 12
    rows = [
        {"id": str(i), "initial": rng.uniform(-0.08, 0.08, 6), "drive": rng.uniform(-0.15, 0.15, (n, 2)),
         "window": np.arange(n), "values": rng.uniform(0.3, 0.7, n)} for i in range(3)
    ]
    packed = batches(rows, targets=True)
    result = {}
    for name in (*RIVALS, G_SENSOR):
        w = initialize(plant, name, 271, packed)
        # Exercise the derivative of both feedback parametrizations away from zero.
        w[2] = 0.17
        _, expected = objective(plant, name, w, packed, True)
        observed = np.array([(objective(plant, name, w + v, packed) - objective(plant, name, w - v, packed))
                             / 2e-6 for v in np.eye(9) * 1e-6])
        maximum = float(np.max(np.abs(expected - observed)))
        require(maximum < 2e-9, "BLOCKED_PROTOCOL_ADJOINT", {"model": name, "max_abs_error": maximum})
        reported = G if name == G_SENSOR else name
        result[reported] = max(maximum, result.get(reported, 0.0))
    return result


def plant_from(model):
    return cell(model, "qicn")
