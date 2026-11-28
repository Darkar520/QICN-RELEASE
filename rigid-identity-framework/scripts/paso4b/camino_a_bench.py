"""Equal-parameter smooth gated bench rival trained through its free rollout."""

import argparse
import json
import os
from pathlib import Path
import sys

os.environ["OPENBLAS_NUM_THREADS"] = "1"
sys.dont_write_bytecode = True
import numpy as np

from memory_rivals import cell, fit_arx_and_rollout, quality, sha
from run_camino_a_trained_rivals_4a import REPLAY, file_sha, output_directory, read_json, write_json
from trained_closed_loop_rivals import FLAGS, LEAK, SEEDS, STABILITY, WEAK, Blocked, fit_digest, fit_grid, require, sigmoid


SMOOTH = 0.003
PARAMETERS = 9


def arrays(rows, need_truth):
    if not need_truth:
        require(all(set(row) == {"id", "initial_state", "inputs"} for row in rows), LEAK)
    state = np.asarray([row["initial_state"] for row in rows], dtype=np.float64)
    drive = np.asarray([row["inputs"] for row in rows], dtype=np.float64)
    require(state.shape == (len(rows), 6) and drive.ndim == 3 and drive.shape[2] == 2
            and np.isfinite(state).all() and np.isfinite(drive).all(), STABILITY)
    targets = np.asarray([row["observed"] for row in rows], dtype=np.float64) if need_truth else None
    if need_truth:
        require(targets.shape == drive.shape[:2] and np.isfinite(targets).all(), STABILITY)
    return state, drive, targets


def basis(x, m, u):
    return np.column_stack((np.ones(len(x)), x, m, u.mean(axis=1)))


def bench_rollout(plant, radii, w, state, drives, derivative=False):
    x, m, previous = np.split(state, 3, axis=1)
    alpha = sigmoid(w["theta"])
    beta = w["feedback"][0]
    weights = w["readout"]
    readout = []
    features = []
    cache = []
    max_gate_output = float(np.max(np.abs(m)))
    max_state = float(np.max(np.abs(x)))
    for u in drives.transpose(1, 0, 2):
        reading = x @ plant.c.T
        pre = basis(x, m, u)
        midpoint = pre @ weights - 0.5
        coupled = np.tanh(beta * midpoint)
        z = alpha * m + reading - previous + radii * coupled[:, None]
        plus, minus = (z + radii) / SMOOTH, (z - radii) / SMOOTH
        next_m = SMOOTH * (np.logaddexp(0, plus) - np.logaddexp(0, minus)) - radii
        phi = basis(x, next_m, u)
        forecast = phi @ weights
        if derivative:
            cache.append((m, pre, midpoint, coupled, plus, minus, phi))
        x = x @ plant.a.T + u @ plant.b.T + next_m @ plant.w.T
        m, previous = next_m, reading
        max_gate_output = max(max_gate_output, float(np.max(np.abs(m))))
        max_state = max(max_state, float(np.max(np.abs(x))))
        readout.append(forecast)
        features.append(phi)
    y = np.stack(readout, axis=1)
    require(np.isfinite(y).all() and math_is_bounded(max_gate_output, radii) and np.isfinite(max_state), STABILITY)
    return y, np.stack(features, axis=1), cache, {
        "max_abs_memory": max_gate_output, "max_abs_state": max_state, "max_abs_output": float(np.max(np.abs(y))),
        "retention": alpha.tolist(), "feedback_gain": float(beta),
        "certificate": "CONTRACTIVE_LINEAR_PLANT_AND_SMOOTH_BOUNDED_MEMORY",
    }


def math_is_bounded(maximum, radii):
    return np.isfinite(maximum) and maximum <= float(np.max(radii)) + 1e-12


def loss(plant, radii, w, data, derivative):
    state, drive, target = data
    result, _, tape, _ = bench_rollout(plant, radii, w, state, drive, derivative)
    residual = result - target
    value = float(np.mean(residual**2))
    if not derivative:
        return value
    grad = {key: np.zeros_like(param) for key, param in w.items()}
    dx, dm, dp = (np.zeros((len(state), 2)) for _ in range(3))
    a = sigmoid(w["theta"])
    beta = w["feedback"][0]
    read = w["readout"]
    all_g = (2 / residual.size) * residual
    for t in reversed(range(len(tape))):
        m, pre, midpoint, coupling, plus, minus, phi = tape[t]
        g = all_g[:, t]
        grad["readout"] += phi.T @ g
        from_memory = g[:, None] * read[3:5] + dx @ plant.w + dm
        v_bar = from_memory * (sigmoid(plus) - sigmoid(minus))
        q_bar = (v_bar * radii).sum(axis=1) * (1 - coupling**2)
        grad["feedback"][0] += q_bar @ midpoint
        grad["theta"] += (v_bar * m).sum(axis=0) * a * (1 - a)
        aux_bar = q_bar * beta
        grad["readout"] += pre.T @ aux_bar
        dx = dx @ plant.a + (v_bar + dp) @ plant.c + (g + aux_bar)[:, None] * read[1:3]
        dm = v_bar * a + aux_bar[:, None] * read[3:5]
        dp = -v_bar
    return value, grad


def plant_and_radii(model):
    plant = cell(model, "qicn")
    radii = plant.last_knot
    require(np.linalg.norm(plant.a, ord=np.inf) < 1 and np.all(radii > 0), STABILITY)
    return plant, radii


def train_sets(payload):
    train, diagnostic = payload["training"], payload["validation"]
    require(len(train) == len(diagnostic) == 32 and payload["fit_window"] == list(range(9)), LEAK)
    identifiers = [block["id"] for block in [*train, *diagnostic]]
    require(len(set(identifiers)) == len(identifiers), LEAK)
    extract = lambda blocks: [row for block in blocks for row in block["rows"]]
    all_rows = extract(train)
    return extract(train[:24]), extract(train[24:]), all_rows, extract(diagnostic)


def gradient_probe(plant, radii, data):
    w = {"theta": np.array([0.4, 1.8]), "feedback": np.array([0.23]),
         "readout": np.array([0.53, 0.23, -0.14, 1.65, 0.32, 0.15])}
    _, gradient = loss(plant, radii, w, data, True)
    errors = []
    for name, values in w.items():
        for i, old in enumerate(values.copy()):
            values[i] = old + 1e-6
            up = loss(plant, radii, w, data, False)
            values[i] = old - 1e-6
            down = loss(plant, radii, w, data, False)
            values[i] = old
            errors.append(abs((up - down) / 2e-6 - gradient[name][i]))
    maximum = max(errors)
    require(maximum < 2e-9, "BLOCKED_CAMINO_A_ADJOINT", maximum)
    return maximum


def fit(payload):
    model = payload["model"]
    plant, radii = plant_and_radii(model)
    tr, va, total, diagnostic = train_sets(payload)

    def dataset(rows):
        state, inputs, y = arrays(rows, True)
        return state, inputs[:, :9], y[:, :9]

    train, validate, final = map(dataset, (tr, va, total))
    grad_error = gradient_probe(plant, radii, tuple(value[:4] for value in train))

    def initialize(seed):
        retention = (0.25, 0.75, 0.98)[SEEDS.index(seed)]
        w = {"theta": np.full(2, np.log(retention / (1 - retention))),
             "feedback": np.zeros(1), "readout": np.zeros(6)}
        _, features, _, _ = bench_rollout(plant, radii, w, train[0], train[1])
        d = features.reshape(-1, 6)
        penalty = np.diag([0.0] + [2e-4] * 5)
        w["readout"] = np.linalg.solve(d.T @ d + penalty, d.T @ train[2].reshape(-1))
        return w

    def train_loss(data):
        def evaluate(w, _epoch, _rng):
            value, gradient = loss(plant, radii, w, data, True)
            return value, gradient, lambda candidate: loss(plant, radii, candidate, data, False)
        return evaluate

    w, audit = fit_grid(initialize, train_loss(train), lambda w: loss(plant, radii, w, validate, False),
                        train_loss(final), ("theta", "feedback"))
    require(sum(v.size for v in w.values()) == PARAMETERS, "BLOCKED_MEMORY_RIVAL_BUDGET")
    state, inputs, y = arrays(diagnostic, True)
    prediction, _, _, stability = bench_rollout(plant, radii, w, state, inputs)
    arx = fit_arx_and_rollout([dict(row, inputs=row["inputs"][:9], observed=row["observed"][:9])
                              for row in total], diagnostic)
    window = payload["diagnostic_window"]
    mean_value = float(np.mean(final[2][:, window]))
    baseline = np.full_like(y, mean_value)
    met = quality(diagnostic, prediction, baseline, arx, window, payload["divisor"])
    centered = y[:, window]
    mse = lambda estimate: float(np.mean((centered - estimate[:, window]) ** 2))
    met["vr"] = 1 - mse(prediction) / mse(baseline)
    require(met["variance_ratio"] >= 0.10 and met["vr"] >= 0.10
            and met["mean_loss"] < min(met["arx_loss"], met["calibration_mean_loss"]), WEAK, met)
    return {"schema": "qicn.camino-a.gated-fit.v1", "family": "R_gated", **FLAGS,
            "param_count": PARAMETERS, "state_dim": 6, "channels": {"input": 2, "output": 1},
            "model_sha256": sha(model), "training_sha256": sha(payload["training"]),
            "internal_validation_ids": [block["id"] for block in payload["training"][24:]],
            "diagnostic_sha256": sha(payload["validation"]), "diagnostic": met,
            "weights": {key: value.tolist() for key, value in w.items()}, "fit_sha256": fit_digest(w),
            "gradient_probe_max_abs_error": grad_error, "stability": stability, "training": audit}


def forecast(payload, frozen):
    require(payload["freeze_sha256"] == file_sha(frozen), REPLAY)
    sealed = read_json(frozen)
    require(sha(payload["model"]) == sealed["model_sha256"] and sealed["param_count"] == PARAMETERS, REPLAY)
    w = {key: np.array(value, dtype=np.float64) for key, value in sealed["weights"].items()}
    require(fit_digest(w) == sealed["fit_sha256"] and sum(v.size for v in w.values()) == PARAMETERS, REPLAY)
    plant, radii = plant_and_radii(payload["model"])
    rows = payload["forecast_input"]
    require(len({row["id"] for row in rows}) == len(rows) and bool(rows), LEAK)
    state, drive, _ = arrays(rows, False)
    predicted, _, _, stable = bench_rollout(plant, radii, w, state, drive)
    require(np.all((predicted >= 0) & (predicted <= 1)), "BLOCKED_FROZEN_PREDICTION")
    return {"schema": "qicn.camino-a.gated-forecast.v1", **FLAGS, "fit_sha256": sealed["fit_sha256"],
            "freeze_sha256": payload["freeze_sha256"], "forecast_input_sha256": sha(rows),
            "rows": [{"id": row["id"], "values": result.tolist()} for row, result in zip(rows, predicted, strict=True)],
            "stability": stable}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("operation", choices=("fit", "forecast"))
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--freeze", type=Path)
    args = p.parse_args()
    folder = None
    try:
        folder = output_directory(args.output, False)
        payload = json.load(sys.stdin)
        result = fit(payload) if args.operation == "fit" else forecast(payload, args.freeze)
        result_path = folder / ("freeze.json" if args.operation == "fit" else "forecast.json")
        write_json(result_path, result)
        print(json.dumps({"verdict": "GATED_RIVAL_FIT" if args.operation == "fit" else "GATED_FORECAST_FROZEN",
                          "sha256": file_sha(result_path), "fit_sha256": result["fit_sha256"], **FLAGS}))
        return 0
    except Blocked as error:
        result = {"verdict": error.reason, "detail": error.detail, **FLAGS}
        if folder:
            write_json(folder / "blocked.json", result)
        print(json.dumps(result, allow_nan=False))
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
