"""Plan, generate and adjudicate the preregistered Opción 1 experiment."""

import argparse
from dataclasses import asdict
from fractions import Fraction
import hashlib
import json
import math
import os
from pathlib import Path
import sys

os.environ["OPENBLAS_NUM_THREADS"] = "1"
sys.dont_write_bytecode = True
import numpy as np

from opcion1_design import (CAUSAL, CONTRASTS, DWELL, EFFECTS, EQUIV, NAMES, NOISE, REFERENCE, REGIMES,
                            acquire, specimens)
from opcion1_fit import BASELINES, baselines, diagnostics, fitted_digest, quality_or_block, train
from opcion1_models import (BUDGET_FAIL, C, FLAGS, G, G_SENSOR, H, L, MODEL_NAMES, PRIMARY, Q, RIVALS, batches,
                            plant_from, proof_budget, rollout)
from trained_closed_loop_rivals import Blocked, require

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "v2"))
from empirical_bernstein import confirmatory_family, interval, power


ALPHA = Fraction(1, 480)
SUPPORT = (Fraction(-1, 3), Fraction(1, 3))
GRID = (64, 128, 256, 384, 512, 768)
MARGIN = 0.004
HOMOTOPY = "RIVAL_REDUCED_TO_SMOOTHED_STOP_HOMOTOPY"
NO_ADVANTAGE = "NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL"
MATCHES = "RIVAL_MATCHES_OR_EXCEEDS_QICN"
LEAK = "BLOCKED_HOLDOUT_LEAK_OR_HORIZON_RESCALING"
ALPHA_ERROR = "BLOCKED_ALPHA_FAMILY_OVERFLOW"
PUBLIC_MODELS = (*MODEL_NAMES, *BASELINES)


def digest(data):
    return hashlib.sha256(json.dumps(data, allow_nan=False, separators=(",", ":"),
                                     sort_keys=True, ensure_ascii=False).encode("utf8")).hexdigest()


def check_alpha(allocation):
    expected = {f"{regime}:{name}" for regime in REGIMES for name in CONTRASTS}
    try:
        values = {key: Fraction(str(value)) for key, value in allocation.items()}
    except (ValueError, ZeroDivisionError, TypeError) as error:
        raise Blocked(ALPHA_ERROR) from error
    require(set(values) == expected and all(0 < a <= ALPHA for a in values.values())
            and sum(values.values()) == Fraction(1, 20), ALPHA_ERROR)
    return values


def alpha_plan():
    return {f"{regime}:{name}": str(ALPHA) for regime in REGIMES for name in CONTRASTS}


def canonical_decimal(alpha):
    precision = 10**60
    word = str((alpha.numerator * precision) // alpha.denominator).rjust(61, "0")
    return word[:-60] + "." + word[-60:]


def check_fit(fitted):
    models = fitted["models"]
    require(set(models) == set(MODEL_NAMES), LEAK)
    expected = {"law", "weights", "budget", "selection", "attempts", "dynamics", *FLAGS}
    for name, row in models.items():
        require(set(row) == expected, LEAK, name)
        law = row["law"]
        require(law == row["selection"]["law"] and (law == name or (name, law) == (G, G_SENSOR)), LEAK, name)
        proof = proof_budget(law, row["weights"])
        require(row["budget"] == proof, BUDGET_FAIL, name)
        weights = np.asarray(row["weights"], dtype=np.float64)
        require(np.isfinite(weights).all() and row["selection"]["fit_sha256"] == fitted_digest(law, weights)
                and row["dynamics"] == diagnostics(law, weights), LEAK, name)
        if name != Q:
            require(row["selection"]["converged"] and row["selection"]["recurrent_movement"] > 1e-8,
                    "BLOCKED_WEAK_MEMORY_RIVAL")
            quality_or_block(row["selection"]["validation"], name)
    return models


def predict(plant, fitted, rows):
    require(all(set(row) == {"id", "initial", "drive", "window"} for row in rows), LEAK)
    models = check_fit(fitted)
    result = {}
    for batch in batches(rows):
        forecasts = {name: rollout(plant, row["law"], np.array(row["weights"]), batch)[0]
                     for name, row in models.items()}
        forecasts |= baselines(plant, fitted["baselines"], batch)
        for key, v in forecasts.items():
            require(np.isfinite(v).all() and np.all((v >= 0) & (v <= 1)), "BLOCKED_FROZEN_PREDICTION", key)
        for i, identifier in enumerate(batch.ids):
            result[identifier] = [forecasts[key][i].tolist() for key in PUBLIC_MODELS]
    return result


def attach_reference(predictions, groups):
    reference = {}
    for group in groups:
        by_name = group["arms"]
        for name, identifier in by_name.items():
            reference[identifier] = predictions[by_name[REFERENCE.get(name, name)]][0]
    return {key: [reference[key], *value] for key, value in predictions.items()}


def score_arm(values, forecasts):
    observed = np.asarray(values, dtype=np.float64)
    predicted = np.asarray(forecasts, dtype=np.float64)
    require(observed.shape == (12,) and predicted.shape == (1 + len(PUBLIC_MODELS), 12)
            and np.all((observed >= 0) & (observed <= 1))
            and np.all((predicted >= 0) & (predicted <= 1)), "BLOCKED_OUT_OF_FROZEN_SUPPORT")
    errors = (observed - predicted)**2
    return {"main": (np.sqrt(errors.mean(axis=1)) / 3).tolist(),
            "quarters": (np.sqrt(errors.reshape(len(predicted), 4, 3).mean(axis=2)) / 3).tolist()}


def score_block(group, scored):
    names = group["arms"]
    arm = {name: scored[key] for name, key in names.items()}
    retained = {}
    for name, l, r in (*EFFECTS, *EQUIV):
        retained[name] = arm[l]["main"][0] - arm[r]["main"][0]
    d = dict(zip(PUBLIC_MODELS, arm["dwell"]["main"][1:], strict=True))
    rf = dict(zip(PUBLIC_MODELS, arm["r_fast"]["main"][1:], strict=True))
    rs = dict(zip(PUBLIC_MODELS, arm["r_slow"]["main"][1:], strict=True))
    r = {name: (rf[name] + rs[name]) / 2 for name in PUBLIC_MODELS}
    combined = {key: (d[key] + r[key]) / 2 for key in PUBLIC_MODELS}
    comparisons = {"D": d, "R": r, "D_plus_R": combined}
    retained.update({part: min(models[name] for name in PRIMARY) - models[Q] for part, models in comparisons.items()})
    return {"id": group["id"], "metrics": comparisons, "r_fast": rf, "r_slow": rs,
            "dwell_by_horizon": dict(zip(PUBLIC_MODELS, arm["dwell"]["quarters"][1:], strict=True)),
            "contrasts": retained}


def instrument_bound(plant, regime):
    rows, groups = specimens(regime, "instrument", 8)
    left, phy, _ = acquire(plant, regime, rows, groups, "instrument-repeat-1")
    right, _, _ = acquire(plant, regime, rows, groups, "instrument-repeat-2")
    maximum = max(math.sqrt(math.fsum((v - q)**2 for v, q in zip(left[key], right[key], strict=True)) / 12) / 3
                  for key in left)
    return {"max_repeat_rms": maximum, "known_sensor_bound": NOISE / 3, "transfer_bound": 0.00001,
            "epsilon": max(maximum, NOISE / 3) + 0.00001,
            "block_ids": [row["id"] for row in groups], "physical_maxima": phy["physical_maxima"]}


def planning(plant, regime, fit):
    fit_models = check_fit(fit)
    require(len(fit_models) == 5, LEAK)
    instrument = instrument_bound(plant, regime)
    rows, groups = specimens(regime, "pilot", 24)
    data, phy, _ = acquire(plant, regime, rows, groups, "pilot")
    forecasts = attach_reference(predict(plant, fit, rows), groups)
    scored = {key: score_arm(values, forecasts[key]) for key, values in data.items()}
    block = [score_block(group, scored) for group in groups]
    ids = {item["id"] for item in block}
    sources = [ids, set(instrument["block_ids"]), set(fit["train_blocks"]), set(fit["validation_blocks"])]
    require(sum(len(x) for x in sources) == len(set.union(*sources)), "BLOCKED_CIRCULAR_PILOT_LEAKAGE")
    by_part = {}
    for name in ("D", "R", "D_plus_R"):
        values = [item["contrasts"][name] for item in block]
        center = math.fsum(values) / len(values)
        s = max(abs(x - center) for x in values)
        effective = (center - MARGIN if regime == "S" else MARGIN - center) - 2 * instrument["epsilon"]
        curve = [{"n": n, "eb_power": power(n, 2 / 3, s, effective, float(ALPHA))[0]} for n in GRID]
        optimistic = None if effective <= 0 else 1 + math.ceil((14 / 9) * math.log(4 / float(ALPHA)) / effective)
        by_part[name] = {"mean": center, "max_deviation": s, "power": curve,
                         "optimistic_necessary_n_zero_variance": optimistic,
                         "effective_margin": effective}
    sizes = [item["n"] for item in by_part["D_plus_R"]["power"] if item["eb_power"] >= 0.8]
    return {"n_frozen": sizes[0] if sizes else GRID[-1],
            "planning_resolution": "POWER_TARGET_ON_GRID" if sizes else "RESOURCE_CEILING_DIAGNOSTIC",
            "pilot_by_protocol": by_part, "instrument": instrument, "pilot_ids": [r["id"] for r in groups],
            "pilot_physical": phy["physical_maxima"], "family_allocation": alpha_plan(),
            "support": [str(x) for x in SUPPORT], "margin": MARGIN, "period_s": 0.01,
            "dwell": list(DWELL), "ramp_ticks": [3, 12], "fits_sha256": digest(fit), **FLAGS}


def bmean(values):
    return math.fsum(values) / len(values)


def review(phase, scored, groups, physical):
    regime, plan, fit = (phase[k] for k in ("regime", "plan", "fit"))
    require(plan["fits_sha256"] == digest(fit), LEAK)
    models = check_fit(fit)
    allocations = check_alpha(plan["family_allocation"])
    require(len(groups) == plan["n_frozen"] and len(scored) == len(groups) * len(NAMES),
            "BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER")
    blocks = [score_block(group, scored) for group in groups]
    block_ids = [r["id"] for r in groups]
    disjoint = set(plan["pilot_ids"] + plan["instrument"]["block_ids"] + fit["train_blocks"] + fit["validation_blocks"])
    require(not (set(block_ids) & disjoint) and len(block_ids) == len(set(block_ids)), "BLOCKED_CIRCULAR_PILOT_LEAKAGE")
    rows = [{"id": name, "range": [float(s) for s in SUPPORT],
             "alpha": canonical_decimal(allocations[f"{regime}:{name}"]),
             "deltas": [block["contrasts"][name] for block in blocks]} for name in CONTRASTS]
    epsilon = plan["instrument"]["epsilon"]
    try:
        computed = confirmatory_family(rows, family_alpha=canonical_decimal(Fraction(1, 60)),
                                       epsilon=epsilon, block_ids=block_ids,
                                       independence_record=physical["independence_receipt"])
    except ValueError as error:
        code = "BLOCKED_SERIAL_DEPENDENCE" if "serial dependence" in str(error) else "BLOCKED_OUT_OF_FROZEN_SUPPORT"
        raise Blocked(code, str(error)) from error
    intervals = {name: {"bounds": asdict(estimate), "serial_p": serial}
                 for name, (estimate, serial) in computed.items()}
    superiority = {name: intervals[name]["bounds"]["lower_bernstein"] > MARGIN for name in ("D", "R", "D_plus_R")}
    interventions = {name: intervals[name]["bounds"]["lower_bernstein"] > 0.015
                     for name, _, _ in EFFECTS}
    interventions |= {name: intervals[name]["bounds"]["lower_bernstein"] > -0.049
                      and intervals[name]["bounds"]["upper_bernstein"] < 0.049 for name, _, _ in EQUIV}
    diagnostics = {}
    raw = {}
    for kind in ("D", "R", "D_plus_R"):
        raw[kind] = {name: bmean([row["metrics"][kind][name] for row in blocks]) for name in PUBLIC_MODELS}
        diagnostics[kind] = {r: asdict(interval([row["metrics"][kind][r] - row["metrics"][kind][Q] for row in blocks],
                                                tuple(map(float, SUPPORT)), float(ALPHA), epsilon)) for r in RIVALS}
    dyn = models[H]["dynamics"]
    homotopy = min(dyn["alpha"]) >= 0.998 and abs(dyn["feedback_gain"]) <= 0.010
    rivals_matching = [name for name in (*PRIMARY, *((H,) if not homotopy else ()))
                       if raw["D_plus_R"][name] <= raw["D_plus_R"][Q]]
    dual_guard = homotopy or all(row[H]["lower_bernstein"] > MARGIN for row in diagnostics.values())
    distinctive = all(superiority.values()) and all(interventions.values()) and dual_guard
    return {
        "verdict": "INTERNAL_DRY_RUN_DISTINCTIVE_VS_NON_HOMOTOPIC_RIVALS" if distinctive else NO_ADVANTAGE,
        "raw_ranking": MATCHES if rivals_matching else "QICN_LOWER_MEAN_NRMSE",
        "rivals_matching_or_exceeding": rivals_matching, "regime": regime, "n_frozen": plan["n_frozen"],
        "homotopy_classification": HOMOTOPY if homotopy else "HOMOTOPY_CRITERION_NOT_MET",
        "homotopy_dynamics": dyn, "intervention_decisions": interventions, "decision_by_protocol": superiority,
        "intervals": intervals, "individual_diagnostics": diagnostics, "mean_nrmse": raw,
        "mean_by_speed": {key: {name: bmean([row[key][name] for row in blocks]) for name in PUBLIC_MODELS}
                          for key in ("r_fast", "r_slow")},
        "mean_by_dwell": {str(t): {name: bmean([row["dwell_by_horizon"][name][i] for row in blocks])
                                  for name in PUBLIC_MODELS} for i, t in enumerate(DWELL)},
        "planning": plan, "physical": physical, "per_block": blocks, **FLAGS,
    }


def run(action, data):
    if action == "score":
        return {key: score_arm(v, data["forecast"][key]) for key, v in data["observed"].items()}
    if action == "review":
        return review(data["phase"], data["scored"], data["groups"], data["physical"])
    if action == "alpha":
        check_alpha(data["allocation"])
        return {"verdict": "ALPHA_VALID"}
    if action == "guard":
        check_fit(data["fitted"])
        return {"verdict": "FIT_VALID"}
    plant = plant_from(data["model"])
    regime = data["regime"]
    if action == "train":
        return train(plant, regime)
    if action == "plan":
        return planning(plant, regime, data["fit"])
    rows, groups = specimens(regime, "reserve", data["n_frozen"])
    if action == "forecast":
        result = attach_reference(predict(plant, data["fit"], rows), groups)
        return {"groups": groups, "forecasts": result}
    require(action == "acquire", "BLOCKED_PROTOCOL_UNKNOWN_ACTION")
    measured, physical, _ = acquire(plant, regime, rows, groups, "reserve")
    return {"measurements": measured, "physical": physical}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("train", "plan", "forecast", "acquire", "score", "review", "alpha", "guard"))
    args = parser.parse_args()
    try:
        value = run(args.action, json.load(sys.stdin))
        print(json.dumps(value, allow_nan=False, sort_keys=True, separators=(",", ":")))
    except Blocked as err:
        print(json.dumps({"verdict": err.reason, "blocked": err.reason, "detail": err.detail, **FLAGS}, allow_nan=False))
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
