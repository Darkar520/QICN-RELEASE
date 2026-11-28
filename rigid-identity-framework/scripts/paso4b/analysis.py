"""Exact stability, pilot planning, and fixed-sample inference for Paso 4B."""

import argparse
import json
import math
import sys
from dataclasses import asdict
from decimal import Decimal, ROUND_FLOOR, localcontext
from fractions import Fraction as Q
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "v2"))
from empirical_bernstein import (alpha_budget, confirmatory_family, radii,
                                 symmetric_two_point)
from small_gain import certify, matrix

DRY = "internal_dry_run_not_external_evidence"
PENDING = "PROSPECTIVE_PENDING_HARDWARE_ACQUISITION"
ARMS = ("sham", "erase", "transplant", "sham_off", "erase_off", "off_target_switch")
CONTRASTS = {
    "erasure_drop": ("erase", "sham", "lower"),
    "transplant_gain": ("erase", "transplant", "lower"),
    "plasticity_off_erasure_drop": ("erase_off", "sham_off", "lower"),
    "sham_equivalence": ("sham", "intact_reference", "equivalence"),
    "off_target_equivalence": ("off_target_switch", "sham", "equivalence"),
}
MEMORY_CONTRAST = "qicn_vs_strong_memory_rival"
JOINT = "joint_with_legacy_kit"
STANDALONE = "eb_standalone_physical_bench"
GRID = (40, 50, 60, 70, 80, 100, 120, 160, 240, 320, 480, 640, 800, 1024,
        1382, 1521, 1600, 2048, 3072, 4096, 8192)


class Blocked(ValueError):
    def __init__(self, reason, detail=None):
        super().__init__(reason)
        self.reason = reason
        self.detail = detail


def require(condition, reason, detail=None):
    if not condition:
        raise Blocked(reason, detail)


def rational(value):
    if type(value) is bool:
        raise ValueError("boolean is not a quantity")
    return Q(str(value))


def nonnegative(rows):
    parsed = tuple(map(rational, rows))
    require(all(x >= 0 for x in parsed), "BLOCKED_NEGATIVE_BOUND")
    return parsed


def matrix_envelope(entry):
    nominal, delta = matrix(entry["nominal"]), matrix(entry["delta"])
    require(len(nominal) == len(delta) and len(nominal[0]) == len(delta[0])
            and all(x >= 0 for row in delta for x in row),
            "BLOCKED_UNCERTAINTY_BOX")
    return tuple(tuple(abs(x) + v for x, v in zip(row, radius))
                 for row, radius in zip(nominal, delta))


def matvec(rows, vector):
    require(len(rows[0]) == len(vector), "BLOCKED_PHYSICAL_DIMENSIONS")
    return tuple(sum(x * y for x, y in zip(row, vector)) for row in rows)


def add(left, right):
    require(len(left) == len(right), "BLOCKED_PHYSICAL_DIMENSIONS")
    return tuple(x + y for x, y in zip(left, right))


def reset_certificate(contract, radii, output_radii):
    target = tuple(map(rational, contract["target"]))
    tolerance = rational(contract["tolerance"])
    require(len(radii) == len(target) and tolerance >= 0 and
            all(abs(x) <= r for x, r in zip(target, radii)), "BLOCKED_RESET_CONTRACT")
    increments = contract["increments"]
    uncertainty = contract.get("delta_increment")
    sensor_indices = contract.get("sensor_indices")
    require(bool(increments) and isinstance(uncertainty, list)
            and len(uncertainty) == len(increments) and isinstance(sensor_indices, list)
            and len(sensor_indices) == len(radii)
            and all(type(index) is int and 0 <= index < len(output_radii) for index in sensor_indices),
            "BLOCKED_RESET_CONTRACT")
    bounds = [(-r, r) for r in radii]
    for row, delta_row in zip(increments, uncertainty):
        steps = tuple(map(rational, row))
        deltas = tuple(map(rational, delta_row))
        require(len(steps) == len(deltas) == len(radii), "BLOCKED_RESET_CONTRACT")
        require(all(delta >= 0 and abs(step) + delta <= 2 * output_radii[index]
                    for step, delta, index in zip(steps, deltas, sensor_indices)),
                "BLOCKED_RESET_INCREMENT_UNPHYSICAL")
        bounds = [(max(-r, min(r, low + step - delta)), max(-r, min(r, high + step + delta)))
                  for (low, high), step, delta, r in zip(bounds, steps, deltas, radii)]
    residual = max(max(abs(a - x), abs(b - x)) for (a, b), x in zip(bounds, target))
    require(residual <= tolerance, "BLOCKED_RESET_UNCERTAINTY")
    return {"intervals": bounds, "residual_upper": residual, "tolerance": tolerance}


def robust_certificate(model):
    names = ("A", "B", "C", "direct", "stop_weights")
    require(all(name in model.get("boxes", {}) for name in names), "BLOCKED_MISSING_FROZEN_COEFFICIENTS")
    try:
        A, B, C, direct, weights = (matrix_envelope(model["boxes"][k]) for k in names)
        result = certify(A, B, C, direct, weights, search_power=model["search_power"],
                         impulse_terms=model["impulse_terms"])
    except (KeyError, TypeError, ValueError, ZeroDivisionError) as err:
        if isinstance(err, Blocked):
            raise
        raise Blocked("BLOCKED_MISSING_OR_INVALID_FROZEN_COEFFICIENTS") from err
    require(result["approved"], "BLOCKED_ROBUST_" + result["reason"])
    domain = model["domain"]
    states = nonnegative(domain["state_radius"])
    force = nonnegative(domain["input_radius"])
    sensors = nonnegative(domain["output_radius"])
    stops = nonnegative(domain["stop_radii"])
    require(min((*states, *force, *sensors, *stops)) > 0, "BLOCKED_PHYSICAL_DOMAIN")
    require(len(C) == len(sensors) and len(B[0]) == len(force)
            and len(A) == len(states) and len(stops) == len(weights[0]),
            "BLOCKED_PHYSICAL_DIMENSIONS")
    # The frozen topology has no feedthrough into the observed output.
    signal = matvec(C, states)
    feedback = add(matvec(direct, signal), matvec(weights, stops))
    successor = add(matvec(A, states), matvec(B, add(force, feedback)))
    require(all(x <= y for x, y in zip(signal, sensors)) and
            all(x <= y for x, y in zip(successor, states)), "BLOCKED_DOMAIN_NOT_INVARIANT")
    reset = reset_certificate(model["reset"], stops, sensors)
    tol = rational(model["phase"]["tolerance_rad"])
    require(0 < tol < Q(314, 100), "BLOCKED_PHASE_CONTRACT")
    return {
        "schema": "qicn.paso4b.plant-cert.v1", "model": model,
        "certificate": {**result, "state_successor_bound": successor,
                        "sensor_upper_bound": signal, "reset": reset},
        "evidence_label": model["evidence_label"], "external_support_certified": False,
    }


def budget(plan):
    extension = plan["allocations"]
    rules = definitions(plan)
    require(set(extension) == set(rules) and rational(plan["family_alpha"]) == Q(1, 20),
            "BLOCKED_ALPHA_FAMILY")
    if "mode" in plan:
        mode = plan["mode"]
        legacy = rational(plan["legacy"]["alpha"]) if mode == JOINT else Q(0)
        chosen = {key: rational(extension[key]) for key in rules}
        require(legacy + sum(chosen.values()) == Q(1, 20) and
                all(value > 0 for value in chosen.values()), "BLOCKED_ALPHA_FAMILY_OVERFLOW")
        step = Q(1, 240) if mode == JOINT else Q(1, 120)
        require(all(value == step for value in chosen.values())
                and legacy == (Q(1, 40) if mode == JOINT else 0),
                "BLOCKED_ALPHA_FAMILY")
        floats = alpha_budget("0.05", [conservative_decimal(x) for x in chosen.values()])
        return dict(zip(chosen, floats))
    try:
        alpha_budget(plan["family_alpha"], [plan["legacy"]["alpha"], *extension.values()])
        return dict(zip(CONTRASTS,
                        alpha_budget(plan["family_alpha"], [extension[k] for k in CONTRASTS])))
    except ValueError as err:
        raise Blocked("BLOCKED_ALPHA_FAMILY_OVERFLOW") from err


def definitions(spec):
    if "mode" not in spec:
        return CONTRASTS
    require(spec["mode"] in (JOINT, STANDALONE), "BLOCKED_MODE")
    return {**CONTRASTS, MEMORY_CONTRAST: ("best_memory", "model_qicn", "lower")}


def conservative_decimal(value):
    with localcontext() as context:
        context.prec = 48
        context.rounding = ROUND_FLOOR
        return str(Decimal(value.numerator) / Decimal(value.denominator))


def check_legacy_budget(payload):
    design = json.loads(payload["design_json"], parse_float=Decimal)
    if payload.get("wrapped"):
        design = design["design"]
    legacy = payload["legacy"]
    pairs = (
        (legacy["alpha"], design["alpha"]),
        (legacy["pulse_alpha"], design["alpha_allocation"]["pulse"]),
        (legacy["pulse_equivalence"], design["pulse"]["negative_equivalence_margin"]),
    )
    require(all(rational(promised) == rational(actual) for promised, actual in pairs)
            and sum(map(rational, design["alpha_allocation"].values())) <= rational(design["alpha"])
            and rational(design["assignment_risk"]["permutation_alpha"])
            == rational(design["alpha_allocation"]["permutation"])
            and payload["n_frozen"] == design["cn3"]["independent_blocks"],
            "BLOCKED_JOINT_FAMILY_CONTRACT")
    return {"approved": True, "external_holdout_used": False, "external_support_certified": False}


def disjoint(*groups):
    seen = {key: set() for key in ("id", "preparation_sha256", "content_sha256", "donor_id")}
    for group in groups:
        for row in group:
            for k, found in seen.items():
                value = row.get(k)
                if value is None and k in ("content_sha256", "donor_id"):
                    continue
                require(value not in found and bool(value), "BLOCKED_CIRCULAR_PILOT_LEAKAGE")
                found.add(value)


def deltas(losses, rules):
    if MEMORY_CONTRAST in rules:
        losses = {**losses, "best_memory": min(rational(losses["model_m1"]), rational(losses["model_m2"]))}
    return {key: rational(losses[left]) - rational(losses[right])
            for key, (left, right, _) in rules.items()}


def estimator_power(n, width, center, deviation, epsilon, alpha, margin, decision):
    constant = radii(n, 0, width, alpha)[0]
    coefficient = 2 * math.log(4 / alpha) / n
    maximum_radius = constant + math.sqrt(coefficient * deviation ** 2 * n / (n - 1))
    if decision == "equivalence":
        slack_low = margin - abs(center) - deviation - 2 * epsilon
        slack_high = margin - max(0.0, abs(center) - deviation) - 2 * epsilon
    else:
        slack_low = center - deviation - margin - 2 * epsilon
        slack_high = center + deviation - margin - 2 * epsilon
    if slack_low > maximum_radius:
        return 1.0
    if slack_high <= constant:
        return 0.0
    masses = []
    for shift, variance, weight in symmetric_two_point(n, deviation):
        target = center + shift
        slack = margin - abs(target) if decision == "equivalence" else target - margin
        if slack > constant + math.sqrt(coefficient * variance) + 2 * epsilon:
            masses.append(weight)
    return math.fsum(masses)


def calibrate(spec, require_reserve=True):
    allocated = budget(spec)
    rules = definitions(spec)
    mode = spec.get("mode")
    control = spec.get("planning_regime") == "generic_memory_control"
    if mode:
        require(spec.get("planning_regime") in ("structural_projection", "generic_memory_control"),
                "BLOCKED_PLANNING_REGIME")
    control_resolution = rational(spec["control_resolution"]) if mode else None
    instrument, effects, audit = (spec[k] for k in ("instrument_pilot", "effect_pilot", "support_audit"))
    disjoint(instrument, effects, audit, spec.get("training_manifest", []),
             spec.get("rival_validation_manifest", []), spec["reserve_manifest"])
    require(min(len(instrument), len(effects), len(audit)) >= 4, "BLOCKED_PILOT_SIZE")
    excess = []
    for row in instrument:
        require(len(row["repeats"]) == 2, "BLOCKED_INSTRUMENT_PILOT")
        excess.extend(abs(rational(sample) - rational(row["reference"])) for sample in row["repeats"])
    instrument_maximum = max(excess)
    transfer = rational(spec["instrument_transfer_bound"])
    cap = rational(spec["max_arm_loss"])
    epsilon = instrument_maximum + transfer
    require(transfer >= 0 and 0 < cap <= 1 and 2 * epsilon < cap,
            "BLOCKED_INSTRUMENT_SUPPORT")
    margins = {k: rational(spec["decision_margins"][k]) for k in rules}
    require(all(2 * epsilon < margin < cap for margin in margins.values()),
            "BLOCKED_PLANNING_MARGIN")
    if mode:
        require(margins[MEMORY_CONTRAST] < control_resolution < cap, "BLOCKED_PLANNING_MARGIN")
    expected_arms = {*ARMS, "intact_reference"}
    if mode:
        expected_arms.update(("model_qicn", "model_m1", "model_m2"))
    for row in [*effects, *audit]:
        values = row["losses"]
        require(all(0 <= rational(v) <= cap for v in values.values()),
                "BLOCKED_PILOT_UNJUSTIFIED_SUPPORT")
        require(set(values) == expected_arms, "BLOCKED_PILOT_INCOMPLETE_ARMS")
    observed = [deltas(row["losses"], rules) for row in effects]
    checked = [deltas(row["losses"], rules) for row in audit]
    for k, (_, _, rule) in rules.items():
        if control and k == MEMORY_CONTRAST:
            require(all(row[k] + 2 * epsilon < control_resolution for row in checked),
                    "BLOCKED_PILOT_CONTROL_RESOLUTION")
        elif rule == "lower":
            require(all(row[k] > margins[k] + 2 * epsilon for row in checked),
                    "BLOCKED_PILOT_EFFECT_ERASURE", {"contrast": k,
                      "minimum": str(min(row[k] for row in checked)),
                      "threshold": str(margins[k] + 2 * epsilon)})
        else:
            require(all(abs(row[k]) + 2 * epsilon < margins[k] for row in checked),
                    "BLOCKED_PILOT_EQUIVALENCE")
    fit = {}
    for k in rules:
        center = sum(row[k] for row in observed) / len(observed)
        deviation = max(abs(row[k] - center) for row in observed)
        fit[k] = (center, deviation)
    pulse_min = 0
    technical_floor = 0
    if mode != STANDALONE:
        legacy = spec["legacy"]
        pulse_slack = rational(legacy["pulse_equivalence"]) - rational(legacy["pulse_bias_bound"])
        require(0 < rational(legacy["pulse_alpha"]) <= rational(legacy["alpha"]) and pulse_slack > 0,
                "BLOCKED_LEGACY_POWER_CONTRACT")
        pulse_min = math.ceil(2 * math.log(10 / float(rational(legacy["pulse_alpha"])))
                              / float(pulse_slack) ** 2)
        technical_floor = max(pulse_min, legacy["schedule_floor"])
        if mode == JOINT:
            require(technical_floor == 2048, "BLOCKED_JOINT_FAMILY_CONTRACT")
    rows = []
    for support_name, half_width in (("narrow", cap), ("wide", Q(1))):
        for spread in (Q(1), Q(2)):
            for shift in (Q(0), epsilon):
                results = []
                for n in GRID:
                    probabilities = {}
                    for k, (_, _, rule) in rules.items():
                        center, deviation = fit[k]
                        margin = margins[k]
                        if control and k == MEMORY_CONTRAST:
                            center = -center
                            margin = -control_resolution
                        if rule == "equivalence":
                            center = abs(center) + shift
                        else:
                            center -= shift
                        require(abs(center) + spread * deviation <= half_width,
                                "BLOCKED_PLANNING_MODEL_OUTSIDE_SUPPORT")
                        probabilities[k] = estimator_power(
                            n, float(2 * half_width), float(center), float(spread * deviation),
                            float(epsilon), allocated[k], float(margin), rule)
                    joint = max(0.0, 1.0 - math.fsum(1 - p for p in probabilities.values()))
                    results.append({"n": n, "per_contrast": probabilities, "joint_power_lower": joint})
                rows.append({"support": support_name, "deviation_multiplier": str(spread),
                             "adverse_margin_shift": str(shift), "rows": results,
                             "n_first_power_80": next((r["n"] for r in results if r["joint_power_lower"] >= .8), None),
                             "n_first_power_90": next((r["n"] for r in results if r["joint_power_lower"] >= .9), None)})
    primary = rows[0]
    chosen = next((r for r in primary["rows"] if r["n"] >= technical_floor
                   and (mode != JOINT or r["n"] == 2048)
                   and r["joint_power_lower"] >= .8), None)
    require(chosen is not None, "BLOCKED_INSUFFICIENT_PLANNED_POWER")
    if not require_reserve:
        return {"provisional_n": chosen["n"], "external_support_certified": False,
                "external_holdout_used": False}
    require(chosen["n"] == len(spec["reserve_manifest"]), "BLOCKED_FROZEN_SAMPLE_SIZE")
    return {
        "schema": "qicn.paso4b.calibration-plan.v2" if mode else "qicn.paso4b.calibration-plan.v1",
        "specification": spec,
        "support": [-cap, cap], "instrument_maximum": instrument_maximum,
        "epsilon_inst": epsilon, "penalty_2eps": 2 * epsilon, "pilot_fit": fit,
        "legacy_pulse_minimum": pulse_min, "joint_gate_floor": technical_floor,
        "n_frozen": chosen["n"], "power_at_frozen_n": chosen, "power_matrix": rows,
        "evidence_label": spec["evidence_label"], "external_support_certified": False,
        **({"external_holdout_used": False} if mode else {}),
    }


def evaluate_intervals(payload):
    plan = payload["plan"]
    spec = plan["specification"]
    budget(spec)
    rules = definitions(spec)
    rows, ids = payload["contrasts"], payload["block_ids"]
    lo, hi = map(rational, plan["support"])
    require(payload["planned_blocks"] == len(ids) == plan["n_frozen"]
            and ids == [row["id"] for row in spec["reserve_manifest"]],
            "BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER")
    require([row["id"] for row in rows] == list(rules), "BLOCKED_CONTRAST_SET")
    for row in rows:
        require(list(map(rational, row["range"])) == [lo, hi] and
                rational(row["alpha"]) == rational(spec["allocations"][row["id"]]),
                "BLOCKED_CONTRAST_FREEZE")
        require(len(row["deltas"]) == len(ids), "BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER")
        raw = list(map(rational, row["deltas"]))
        require(all(lo <= x <= hi for x in raw), "BLOCKED_OUT_OF_FROZEN_SUPPORT")
        row["deltas"] = list(map(float, raw))
        row["range"] = [float(lo), float(hi)]
        if "mode" in spec:
            row["alpha"] = conservative_decimal(rational(row["alpha"]))
    try:
        computed = confirmatory_family(
            rows, family_alpha=conservative_decimal(rational(spec["family_alpha"])),
            epsilon=float(rational(plan["epsilon_inst"])),
            block_ids=ids, independence_record=payload["independence_record_sha256"],
        )
    except ValueError as err:
        if "serial dependence alarm" in str(err):
            raise Blocked("BLOCKED_SERIAL_DEPENDENCE", str(err)) from err
        raise
    out = {}
    for k, (_, _, rule) in rules.items():
        interval, alarm = computed[k]
        margin = float(rational(spec["decision_margins"][k]))
        if rule == "equivalence":
            clear = interval.lower_bernstein > -margin and interval.upper_bernstein < margin
        else:
            clear = interval.lower_bernstein > margin
        out[k] = {"interval": asdict(interval), "dependence_p": alarm, "passed": clear}
    return out


def main():
    parser = argparse.ArgumentParser()
    actions = {"certify": robust_certificate, "calibrate": calibrate, "infer": evaluate_intervals,
               "legacy_budget": check_legacy_budget, "plan_count": lambda spec: calibrate(spec, False)}
    parser.add_argument("operation", choices=actions)
    args = parser.parse_args()
    try:
        result = actions[args.operation](json.load(sys.stdin, parse_float=Decimal))
    except Blocked as err:
        print(json.dumps({"blocked": err.reason, "external_holdout_used": False,
                          "external_support_certified": False,
                          **({"detail": err.detail} if err.detail is not None else {})}))
        return 2
    except (KeyError, TypeError, ValueError, OverflowError, ZeroDivisionError) as err:
        print(json.dumps({"blocked": "BLOCKED_EXTENSION_INPUT", "detail": str(err), "external_holdout_used": False,
                          "external_support_certified": False}))
        return 2
    print(json.dumps(result, default=str, allow_nan=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
