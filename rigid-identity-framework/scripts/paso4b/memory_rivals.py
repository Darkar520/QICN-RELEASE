"""Matched-capacity nonlinear state-space and recurrent predictors for a civil bench."""

import argparse
import hashlib
import json
import math
import sys
from dataclasses import dataclass
from fractions import Fraction

import numpy as np


FAMILIES = ("qicn", "m1", "m2")
RIDGE = 2e-4
PARAMETERS = 9
STATE_DIM = 6
# Five dense 2-by-2 products, linear combinations, a nine-term readout,
# and two activations with three arithmetic operations and two comparisons each.
FLOPS_PER_STEP = 61
COMPARISONS_PER_STEP = 4
FLAGS = {"external_support_certified": False, "external_holdout_used": False}


class ContractError(ValueError):
    def __init__(self, reason, detail=None):
        super().__init__(reason)
        self.detail = detail


def demand(ok, reason, detail=None):
    if not ok:
        raise ContractError(reason, detail)


def sha(data):
    encoded = json.dumps(data, sort_keys=True, separators=(",", ":"), allow_nan=False, ensure_ascii=False)
    return hashlib.sha256(encoded.encode("utf-8")).hexdigest()


def scalar(value):
    return float(Fraction(str(value)))


@dataclass(frozen=True)
class Cell:
    a: np.ndarray
    b: np.ndarray
    c: np.ndarray
    w: np.ndarray
    recurrent: np.ndarray
    first_knot: np.ndarray
    last_knot: np.ndarray
    final_slope: float


def cell(model, family):
    nominal = {k: np.array([[scalar(x) for x in row] for row in model["boxes"][k]["nominal"]])
               for k in ("A", "B", "C", "direct", "stop_weights")}
    a, b, c, h, w = (nominal[k] for k in ("A", "B", "C", "direct", "stop_weights"))
    r = np.array(list(map(scalar, model["domain"]["stop_radii"])))
    demand(all(matrix.shape == (2, 2) for matrix in (a, b, c, h, w)) and r.shape == (2,),
           "BLOCKED_MEMORY_RIVAL_BUDGET")
    if family == "qicn":
        matrix, first, last, slope = np.eye(2), r, r, 1.0
    elif family == "m1":
        matrix = np.array([[0.875, 0.03125], [0.03125, 0.875]])
        first, last, slope = 0.35 * r, r, 0.85
    elif family == "m2":
        matrix = np.array([[0.875, -0.03125], [0.03125, 0.875]])
        first, last, slope = 0.50 * r, r, 0.75
    else:
        raise ContractError("BLOCKED_WEAK_MEMORY_RIVAL")
    return Cell(a + b @ h @ c, b, c, b @ w, matrix, first, last, slope)


def finite_array(data, tail, code):
    value = np.asarray(data, dtype=np.float64)
    demand(value.ndim >= len(tail) and tuple(value.shape[-len(tail):]) == tail
           and bool(np.all(np.isfinite(value))), code)
    return value


def activation(drive, family):
    absolute = np.abs(drive)
    low = np.minimum(absolute, family.first_knot)
    high = np.minimum(absolute, family.last_knot)
    return np.copysign(low + family.final_slope * (high - low), drive)


def traces(rows, family):
    demand(len(rows) > 0, "BLOCKED_MEMORY_RIVAL_INPUTS")
    initial = finite_array([row["initial_state"] for row in rows], (STATE_DIM,), "BLOCKED_MEMORY_RIVAL_INPUTS")
    inputs = finite_array([row["inputs"] for row in rows], (2,), "BLOCKED_MEMORY_RIVAL_INPUTS")
    demand(initial.shape == (len(rows), STATE_DIM) and inputs.ndim == 3 and inputs.shape[1] >= 2,
           "BLOCKED_MEMORY_RIVAL_INPUTS")
    state, memory, previous = np.split(initial, 3, axis=1)
    output = np.empty((len(rows), inputs.shape[1], PARAMETERS), dtype=np.float64)
    physical = []
    for index, drive in enumerate(inputs.transpose(1, 0, 2)):
        reading = state @ family.c.T
        new_memory = activation(memory @ family.recurrent.T + reading - previous, family)
        # Capture the pre-update state and new memory at the sample boundary.
        output[:, index, 0] = 1.0
        output[:, index, 1:] = np.concatenate((state, new_memory, previous, drive), axis=1)
        physical.append((state, reading, new_memory))
        state = state @ family.a.T + drive @ family.b.T + new_memory @ family.w.T
        previous, memory = reading, new_memory
    return output, np.stack([x for x, _, _ in physical], axis=1), np.stack([y for _, y, _ in physical], axis=1)


def transition_certificate(model, family, operator):
    # For each nonexpansive scalar activation, an operator-norm bound suffices.
    # The upper bound for a + b H c and for b W is composed uniformly here.
    state = float(np.linalg.norm(operator.a, ord=np.inf))
    memory = float(np.linalg.norm(operator.recurrent, ord=np.inf))
    observe = float(np.linalg.norm(operator.c, ord=np.inf))
    feedback = float(np.linalg.norm(operator.w, ord=np.inf))
    demand(state < 1 and memory <= 1, "BLOCKED_WEAK_MEMORY_RIVAL")
    if family != "qicn":
        # Weighted max norm on (x,m,p) for the leaky cells. For positive weights
        # (1, 16, 3/5), bound m' first and substitute in x'.
        m_prime = (memory * 16 + observe + 0.6) / 16
        rho = max(m_prime, state + feedback * 16 * m_prime, observe / 0.6)
        demand(rho < 1, "BLOCKED_WEAK_MEMORY_RIVAL", {"family": family, "radius_upper": rho})
    else:
        # The pure stop can retain memory at rest. Its certified Lur'e plant
        # uses the separate robust small-gain gate instead of a false state contraction.
        rho = 1.0
    return memory, rho


def ridge(design, observed):
    dimension = design.shape[1]
    penalty = RIDGE * np.eye(dimension)
    penalty[0, 0] = 0
    return np.round(np.linalg.solve(design.T @ design + penalty, design.T @ observed), 12)


def fit_arx_and_rollout(training, validation):
    y = np.asarray([row["observed"] for row in training])
    u = np.array([row["inputs"] for row in training])
    matrix = np.concatenate((np.ones(y[:, 1:, None].shape), y[:, :-1, None], u[:, 1:]), axis=2)
    coefficients = ridge(matrix.reshape(-1, 4), y[:, 1:].reshape(-1))
    demand(abs(coefficients[1]) < 1, "BLOCKED_ARX_BASELINE_UNSTABLE")
    v = np.array([row["inputs"] for row in validation])
    result = np.empty(v.shape[:-1])
    result[:, 0] = np.array([row["observed"][0] for row in validation])
    for i in range(1, v.shape[1]):
        result[:, i] = coefficients[0] + coefficients[1] * result[:, i - 1] + v[:, i] @ coefficients[2:]
    return result


def errors(y, estimates, window, divisor):
    return np.sqrt(np.mean((y[:, window] - estimates[:, window]) ** 2, axis=1)) / divisor


def quality(validation, predicted, baseline, arx, window, divisor):
    observed = np.asarray([row["observed"] for row in validation], dtype=np.float64)
    denominator = np.var(observed[:, window])
    demand(denominator > 0, "BLOCKED_WEAK_MEMORY_RIVAL")
    return {"variance_ratio": float(np.var(predicted[:, window]) / denominator),
            "mean_loss": float(np.mean(errors(observed, predicted, window, divisor))),
            "calibration_mean_loss": float(np.mean(errors(observed, baseline, window, divisor))),
            "arx_loss": float(np.mean(errors(observed, arx, window, divisor)))}


def fit_frozen(payload):
    model, training, validation, forecast = (payload[k] for k in ("model", "training", "validation", "forecast_input"))
    window, fit_window, divisor = payload["window"], payload["fit_window"], payload["divisor"]
    want_qualified = payload.get("verify_quality", True)
    train = [row for block in training for row in block["rows"]]
    diagnostic = [row for block in validation for row in block["rows"]]
    demand(len(training) >= 4 and len(validation) >= 4 and math.isfinite(divisor) and divisor > 0,
           "BLOCKED_WEAK_MEMORY_RIVAL")
    y_train = np.array([row["observed"] for row in train], dtype=np.float64)
    y_diag = np.array([row["observed"] for row in diagnostic], dtype=np.float64)
    mean_prediction = np.full_like(y_diag, np.mean(y_train[:, window]))
    # The ARX model receives the same window of calibration rows and an observed
    # first diagnostic sample. The nonlinear models must predict from their state.
    arx_training = [{**row, "inputs": [row["inputs"][i] for i in fit_window],
                     "observed": [row["observed"][i] for i in fit_window]} for row in train]
    arx = fit_arx_and_rollout(arx_training, diagnostic)
    block_manifest = [{k: row[k] for k in ("id", "preparation_sha256", "content_sha256", "donor_id")}
                      for row in training]
    budget = {
        "param_count": PARAMETERS, "state_dim": STATE_DIM, "channels": {"input": 2, "output": 1},
        "flops_per_step": FLOPS_PER_STEP, "comparisons_per_step": COMPARISONS_PER_STEP,
        "window_steps": len(fit_window), "training_rows_sha256": sha(train),
        "training_blocks_sha256": sha(block_manifest)
    }
    fits = {}
    forecasts = {}
    for family in FAMILIES:
        operator = cell(model, family)
        norm, radius = transition_certificate(model, family, operator)
        train_features, _, _ = traces(train, operator)
        diag_features, _, _ = traces(diagnostic, operator)
        matrix = train_features[:, fit_window].reshape(-1, PARAMETERS)
        rank = np.linalg.matrix_rank(matrix)
        demand(rank == PARAMETERS, "BLOCKED_WEAK_MEMORY_RIVAL", {"family": family, "rank": int(rank)})
        coefficients = ridge(matrix, y_train[:, fit_window].reshape(-1))
        metric = quality(diagnostic, diag_features @ coefficients, mean_prediction, arx, window, divisor)
        if family != "qicn" and want_qualified:
            demand(metric["variance_ratio"] >= 0.10
                   and metric["mean_loss"] < min(metric["calibration_mean_loss"], metric["arx_loss"]),
                   "BLOCKED_WEAK_MEMORY_RIVAL", {"family": family, **metric})
        projected = []
        if forecast:
            reserve_features, _, _ = traces(forecast, operator)
            numbers = np.round(reserve_features @ coefficients, 12)
            demand(np.isfinite(numbers).all() and np.all((0 <= numbers) & (numbers <= 1)),
                   "BLOCKED_FROZEN_PREDICTION", {"family": family, "minimum": float(np.min(numbers)),
                   "maximum": float(np.max(numbers)), "validation": metric})
            projected = [{"id": row["id"], "values": values.tolist()} for row, values in zip(forecast, numbers)]
        fit = {"family": family, "budget": budget, "coefficients": coefficients.tolist(),
               "recurrence_norm": norm, "radius_upper": radius, "validation": metric,
               "forecast_sha256": sha(projected)}
        fits[family] = {**fit, "fit_receipt_sha256": sha(fit)}
        forecasts[family] = projected
    return {"fits": fits, "forecasts": forecasts, **FLAGS}


def simulate(payload):
    current = cell(payload["model"], payload["family"])
    features, states, sensor = traces(payload["rows"], current)
    weights = finite_array(payload["truth_weights"], (PARAMETERS,), "BLOCKED_MEMORY_RIVAL_INPUTS")
    scores = features @ weights
    demand(np.isfinite(scores).all() and np.all((0 <= scores) & (scores <= 1)), "BLOCKED_PHYSICAL_RANGE")
    return {"scores": np.round(scores, 12).tolist(), "states": np.round(states, 12).tolist(),
            "sensor": np.round(sensor, 12).tolist(), **FLAGS}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    operations = {"fit": fit_frozen, "simulate": simulate}
    parser.add_argument("operation", choices=operations)
    args = parser.parse_args()
    try:
        print(json.dumps(operations[args.operation](json.load(sys.stdin)), allow_nan=False))
    except ContractError as error:
        print(json.dumps({"blocked": str(error), **FLAGS,
                          **({"detail": error.detail} if error.detail is not None else {})}))
        raise SystemExit(2) from None
    except (KeyError, TypeError, ValueError, np.linalg.LinAlgError) as error:
        print(json.dumps({"blocked": "BLOCKED_MEMORY_RIVAL_INPUTS", "detail": str(error), **FLAGS}))
        raise SystemExit(2) from None
