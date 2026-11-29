"""Training-only model selection and baseline quality gates for Opción 1."""

from hashlib import sha256

import numpy as np

from opcion1_design import acquire, competence, specimens, with_values
from opcion1_models import (C, FLAGS, G, G_SENSOR, H, L, Q, REC_WIDTH, RIVALS, SEEDS, WEAK, batches, gated_metadata,
                            gradient_check, initialize, objective, proof_budget, ridge, rollout)
from trained_closed_loop_rivals import fit_digest, require


NO_MEMORY = "LINEAR_NO_MEMORY"
BASELINES = ("MEAN", "ARX", NO_MEMORY)


def fitted_digest(law, weights):
    return sha256(f"{law}:{fit_digest({'w': weights})}".encode("ascii")).hexdigest()


def norm_inf(vec):
    return float(np.max(np.abs(vec)))


def converged(curve):
    first, last = curve[0], curve[-1]
    if len(curve) >= 9 and last["gradient_max"] <= 2e-6:
        return True
    if len(curve) < 25 or last["gradient_max"] > 0.10 * first["gradient_max"]:
        return False
    older = curve[-13]["objective"]
    return (older - last["objective"]) / max(older, 1e-12) <= 1e-4


def lbfgs(plant, model, initial, packed, short_weight, max_iterations=300):
    x = initial.copy()
    value, grad = objective(plant, model, x, packed, True, short_weight)
    curve = [{"objective": value, "gradient_max": norm_inf(grad), "step": 0.}]
    history = []
    for _ in range(max_iterations):
        q = grad.copy()
        coefficients = []
        for s, y, inv in reversed(history):
            a = inv * (s @ q)
            coefficients.append(a)
            q -= a * y
        scale = (history[-1][0] @ history[-1][1]) / (history[-1][1] @ history[-1][1]) if history else 1.0
        direction = scale * q
        for (s, y, inv), a in zip(history, reversed(coefficients), strict=True):
            direction += s * (a - inv * (y @ direction))
        if grad @ direction <= 0:
            direction = grad.copy()
        direction *= min(1., 2.0 / max(norm_inf(direction), 1e-30))
        slope = grad @ direction
        accepted = False
        for attempt in range(21):
            step = 2. ** -attempt
            trial = x - step * direction
            forecast = objective(plant, model, trial, packed, short_weight=short_weight)
            if np.isfinite(forecast) and forecast < value and forecast <= value - 1e-4 * step * slope:
                accepted = True
                break
        if not accepted:
            break
        new_value, new_grad = objective(plant, model, trial, packed, True, short_weight)
        delta, curvature = trial - x, new_grad - grad
        inner = delta @ curvature
        if inner > 1e-14:
            history = [*history, (delta, curvature, 1. / inner)][-8:]
        x, value, grad = trial, new_value, new_grad
        curve.append({"objective": value, "gradient_max": norm_inf(grad), "step": step,
                      "backtracking_reductions": attempt})
        if converged(curve):
            break
    return x, curve


def linear_features(plant, batch):
    features = []
    x = batch.initial[:, :2]
    for u in batch.drive:
        features.append(np.column_stack((np.ones(len(x)), x, u)))
        x = x @ plant.a.T + u @ plant.b.T
    return np.stack(features, axis=1)


def baseline_fits(plant, packed, raw):
    linear, observed, lags, current, first, first_y = [], [], [], [], [], []
    for batch in packed:
        feat = linear_features(plant, batch)
        y = np.vstack([raw[name] for name in batch.ids])
        linear.append(feat.reshape(-1, feat.shape[-1]))
        observed.append(y.ravel())
        lags.append(np.concatenate((feat[:, 1:], y[:, :-1, None]), axis=-1).reshape(-1, feat.shape[-1] + 1))
        current.append(y[:, 1:].ravel())
        first.append(np.column_stack((np.ones(len(y)), batch.initial, batch.drive[0])))
        first_y.append(y[:, 0])
    x_lag, y_lag = np.vstack(lags), np.concatenate(current)
    arx = ridge(x_lag, y_lag)
    if abs(arx[-1]) >= 0.999:
        coefficient = np.copysign(0.999, arx[-1])
        arx = np.r_[ridge(x_lag[:, :-1], y_lag - coefficient * x_lag[:, -1]), coefficient]
    return {"mean": float(np.mean(np.concatenate(observed))),
            "linear": ridge(np.vstack(linear), np.concatenate(observed)).tolist(), "arx": arx.tolist(),
            "initial": ridge(np.vstack(first), np.concatenate(first_y)).tolist()}


def baselines(plant, fit, batch):
    feat = linear_features(plant, batch)
    full = np.empty(feat.shape[:2])
    full[:, 0] = np.column_stack((np.ones(len(full)), batch.initial, batch.drive[0])) @ fit["initial"]
    predicted = feat @ fit["arx"][:-1]
    for t in range(1, full.shape[1]):
        full[:, t] = predicted[:, t] + fit["arx"][-1] * full[:, t - 1]
    return {"MEAN": np.full((len(full), 12), fit["mean"]), "ARX": full[:, batch.window],
            NO_MEMORY: feat[:, batch.window] @ fit["linear"]}


def quality_data(plant, packed, base_fit):
    refs = {name: [] for name in BASELINES}
    for batch in packed:
        for name, result in baselines(plant, base_fit, batch).items():
            refs[name].append(result)
    return {key: np.concatenate(v) for key, v in refs.items()}


def assess(target, estimated, baselines_by_name):
    def rms(value):
        return float(np.mean(np.sqrt(np.mean((target - value)**2, axis=1)) / 3))
    mse = float(np.mean((target - estimated)**2))
    return {"rms": rms(estimated), "vr": 1 - mse / float(np.mean((target - baselines_by_name["MEAN"])**2)),
            "prediction_variance_ratio": float(np.var(estimated) / np.var(target)),
            "baseline_rms": {name: rms(predicted) for name, predicted in baselines_by_name.items()}}


def quality(result):
    return (result["vr"] >= 0.10 and result["prediction_variance_ratio"] >= 0.10
            and all(result["rms"] < loss for loss in result["baseline_rms"].values()))


def quality_or_block(result, model):
    require(quality(result), WEAK,
            {"model": model, **result})


def diagnostics(name, w):
    if name in (G, G_SENSOR):
        from trained_closed_loop_rivals import sigmoid
        return {"retention_at_zero_activity": float(1 - sigmoid(w[0])),
                "gate_update_at_unit_activity": float(sigmoid(w[0] + w[1]))}
    if name in (L, C, H):
        alpha, beta, _ = gated_metadata(name, w)
        return {"alpha": alpha.tolist(), "feedback_gain": beta,
                **({"conditional_memory_lipschitz_upper": float(max(alpha)) + 0.004} if name == C else {})}
    return {"retention_exact_interior": 1.0}


def train(plant, regime, progress=lambda *args: None):
    long_only = regime == "C2"
    stages = [("train", 16), ("validation", 8)]
    if not long_only:
        stages += [("short-train", 16), ("short-diagnostic", 8)]
    data = {}
    for label, count in stages:
        rows, groups = (competence if label.startswith("short-") else specimens)(regime, label, count)
        targets, _, raw = acquire(plant, regime, rows, groups, label, full=True)
        data[label] = (batches(with_values(rows, targets), targets=True), groups, raw)
    fit, train_groups, raw = data["train"]
    validation, val_groups, _ = data["validation"]
    qualification = validation
    if not long_only:
        short_train, train_extra, raw_short = data["short-train"]
        qualification, qualification_groups, _ = data["short-diagnostic"]
        fit = [*fit, *short_train]
        train_groups = [*train_groups, *train_extra]
        val_groups = [*val_groups, *qualification_groups]
        raw |= raw_short
    train_ids = [group["id"] for group in train_groups]
    validation_ids = [group["id"] for group in val_groups]
    require(len(set(train_ids + validation_ids)) == len(train_ids) + len(validation_ids),
            "BLOCKED_PROTOCOL_DESIGN")
    baseline = baseline_fits(plant, fit, raw)
    references = quality_data(plant, validation, baseline)
    targets = np.concatenate([batch.target for batch in validation])
    short_refs = quality_data(plant, qualification, baseline)
    short_targets = np.concatenate([batch.target for batch in qualification])
    trained = {}
    for name in (Q, *RIVALS):
        attempts = []
        candidates = []
        laws = ((G, G_SENSOR) if long_only else (G_SENSOR, G)) if name == G else (name,)
        factors = (1,) if long_only else (1, 4, 16)
        for law, factor in ((law, factor) for law in laws for factor in factors):
            for seed in (SEEDS[:1] if name == Q else SEEDS):
                start = initialize(plant, law, seed, fit, factor, cap_start=0.984 if long_only else 0.98499)
                result, curve = (start, []) if name == Q else lbfgs(
                    plant, law, start, fit, factor, max_iterations=200 if long_only else 300)
                width = REC_WIDTH[law]
                movement = float(np.linalg.norm(result[:width] - start[:width]))
                forecast = np.concatenate([rollout(plant, law, result, batch)[0] for batch in validation])
                long_result = assess(targets, forecast, references)
                valid = long_result
                if not long_only:
                    short_forecast = np.concatenate([rollout(plant, law, result, batch)[0] for batch in qualification])
                    valid = assess(short_targets, short_forecast, short_refs)
                eligible = name == Q or (converged(curve) and movement > 1e-8)
                attempts.append({"seed": seed, "law": law, "short_weight": factor, "curve": curve, "validation": valid,
                                 "converged": eligible, "long_validation": long_result,
                                 "recurrent_movement": movement, "fit_sha256": fitted_digest(law, result)})
                progress(name, attempts[-1])
                if eligible and (name == Q or quality(valid)):
                    candidates.append((long_result["rms"], seed, result, attempts[-1]))
            if name != Q and candidates:
                break
        if not candidates:
            raise_training(name, attempts)
        _, _, weights, selected = min(candidates, key=lambda row: (row[0], row[1]))
        if name != Q:
            quality_or_block(selected["validation"], name)
        law = selected["law"]
        trained[name] = {"law": law, "weights": weights.tolist(), "budget": proof_budget(law, weights),
                         "selection": selected, "attempts": attempts, "dynamics": diagnostics(law, weights), **FLAGS}
    return {"models": trained, "baselines": baseline, "train_blocks": train_ids,
            "validation_blocks": validation_ids, "adjoint": gradient_check(plant), **FLAGS}


def raise_training(name, attempts):
    require(False, WEAK, {"model": name, "reason": "NO_CONVERGED_QUALIFIED_START",
                           "seeds": [{"seed": item["seed"], "steps": len(item["curve"]) - 1,
                                      "law": item["law"], "short_weight": item["short_weight"],
                                      "converged": item["converged"],
                                      "start": item["curve"][0], "end": item["curve"][-1],
                                      "recurrent_movement": item["recurrent_movement"],
                                      "validation": item["validation"]} for item in attempts]})
