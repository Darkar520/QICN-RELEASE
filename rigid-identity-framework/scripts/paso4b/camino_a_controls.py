"""Deterministic gradient tests and negative controls through Camino A contracts."""

import os

os.environ["OPENBLAS_NUM_THREADS"] = "1"
import numpy as np

from trained_closed_loop_rivals import (
    BUDGET, FAMILIES, FLAGS, LEAK, MATCHES, NO_ADVANTAGE, STABILITY, WEAK, Blocked, Plant,
    assert_partition, fit_grid, initialized, objective, recurrent_keys, require, rollout,
)
from run_camino_a_trained_rivals_4a import decision, quality_rivals


def physical(q, p, gain=0.2):
    return {"A": np.array([[0.7, 0.03], [0, 0.41]]), "B": np.full((2, q), gain),
            "C": np.linspace(0.12, 0.7, p * 2).reshape(p, 2), "D": np.full((p, q), gain * 0.3),
            "contraction": {"strictly_contractive": True, "q_lyapunov": 0.75}}


def gradient_probe():
    rng = np.random.default_rng(23)
    results = {}
    for q in (1, 3):
        p = 3
        plant = Plant.prepare(physical(q, p), 0.5, 0.6, 3)
        inputs = rng.normal(0, 0.4, (14, 3, q))
        output = rng.normal(0, 0.3, (14, 3, p))
        prefix, target = output[:3], output[3:]
        for family in FAMILIES:
            w = initialized(family, q, p, 2, 271)
            _, expected = objective(plant, family, w, inputs, prefix, target, True)
            errors = []
            for name, matrix in w.items():
                for index in np.ndindex(matrix.shape):
                    old = matrix[index]
                    matrix[index] = old + 1e-6
                    up = objective(plant, family, w, inputs, prefix, target, False)
                    matrix[index] = old - 1e-6
                    down = objective(plant, family, w, inputs, prefix, target, False)
                    matrix[index] = old
                    errors.append(abs((up - down) / 2e-6 - expected[name][index]))
            error = max(errors)
            require(error < 2e-9, "BLOCKED_CAMINO_A_ADJOINT", error)
            results[f"{family}:{q}x{p}"] = error
    return results


def synthetic_fit():
    plant = Plant.prepare(physical(1, 3), 0.5, 0.6, 3)
    rng = np.random.default_rng(114)
    truth = initialized("R1", 1, 3, 2, 101)
    truth["L"][:] = np.array([[0.28], [0.12], [-0.13], [0.31]])
    truth["V"][:] = np.array([[0.22], [-0.29]])
    truth["W"] *= 1.5
    truth["bo"][:] = [0.08]

    def sample():
        x = rng.normal(0, 0.45, (34, 12, 1))
        prefix = rng.normal(0, 0.05, (3, 12, 3))
        target, _, _ = rollout(plant, "R1", truth, x, prefix)
        return x, prefix, target

    train, tuning, sealed = sample(), sample(), sample()

    def init(seed):
        return initialized("R1", 1, 3, 2, seed)

    def train_step(w, _epoch, _rng):
        value, gradient = objective(plant, "R1", w, *train, True)
        return value, gradient, lambda candidate: objective(plant, "R1", candidate, *train, False)

    def tuning_loss(w):
        return objective(plant, "R1", w, *tuning, False)

    w, fit = fit_grid(init, train_step, tuning_loss, train_step, recurrent_keys("R1"))
    inputs, prefix, target = sealed
    pred, _, stability = rollout(plant, "R1", w, inputs, prefix)
    # A fixed stop reference is intentionally out of family for the constructed
    # recurrent truth. The purpose is testing the scientific stop decision.
    reference = []
    x = prefix.transpose(1, 0, 2).reshape(inputs.shape[1], -1) @ plant.y_map.T
    for u, transfer in zip(inputs[:3], plant.u_map, strict=True):
        x += u @ transfer.T
    m = np.zeros(inputs.shape[1])
    y0 = y1 = prefix[-1, :, 0]
    for u in inputs[3:]:
        m = np.clip(m + y1 - y0, -0.15, 0.15)
        total = u + 0.15 * m[:, None]
        y = x @ plant.c.T + total @ plant.d.T
        x = x @ plant.a.T + total @ plant.b.T
        y0, y1 = y1, y[:, 0]
        reference.append(y)
    scale = np.std(target)
    loss_r = float(np.sqrt(np.mean((target - pred) ** 2)) / scale)
    loss_q = float(np.sqrt(np.mean((target - np.stack(reference)) ** 2)) / scale)
    require(loss_r < loss_q and fit["recurrent_parameter_displacement"] > 1e-8,
            "BLOCKED_CAMINO_A_FIXTURE_EXPECTATION")
    return {"R1": loss_r, "QICN": loss_q, "n_steps": stability["steps"],
            "epochs": fit["epochs"], "updated_recurrent_weights": fit["recurrent_parameter_displacement"]}


def self_test():
    return {"verdict": "CAMINO_A_TYPED_FIXTURE_PASS", **FLAGS, "gradient_max_errors": gradient_probe(),
            "trained_closed_loop_fixture": synthetic_fit(), "evidence_label": "synthetic_shape_fixture"}


CONTROL_IDS = (
    "nc_a1_budget_exceeded", "nc_a2_holdout_leak_or_teacher_forcing", "nc_a3_unstable_rollout",
    "nc_a4_undertrained_weak_rival", "nc_a5_trained_rival_matches_qicn_blocks_claim",
)


def control(name):
    plant = Plant.prepare(physical(1, 3), 0.5, 0.6, 3)
    weights = initialized("R1", 1, 3, 2, 101)
    if name == CONTROL_IDS[0]:
        used = plant.corrected_count(weights, BUDGET["gvt"])
        plant.corrected_count({**weights, "unapproved": np.zeros(BUDGET["gvt"] - used + 1)}, BUDGET["gvt"])
    elif name == CONTROL_IDS[1]:
        for adverse in (
            lambda: assert_partition(["train", "reserve"], ["train"], ["reserve"], ["reserve"]),
            lambda: rollout(plant, "R1", weights, np.zeros((9, 1, 1)), np.zeros((9, 1, 3))),
        ):
            try:
                adverse()
            except Blocked as err:
                require(err.reason == LEAK, "BLOCKED_CAMINO_A_CONTROL_WRONG_REASON", err.reason)
            else:
                return {"verdict": "CAMINO_A_CONTROL_UNEXPECTEDLY_PASSED", **FLAGS}
        raise Blocked(LEAK, {"overlapping_training_identity": "rejected", "oversized_prefix": "rejected"})
    elif name == CONTROL_IDS[2]:
        strong = Plant.prepare(physical(1, 3, gain=4.0), 0.5, 0.6, 3)
        u = np.zeros((11, 1, 1))
        u[4:] = 1e308
        with np.errstate(over="ignore", invalid="ignore"):
            rollout(strong, "R1", weights, u, np.zeros((3, 1, 3)))
    elif name == CONTROL_IDS[3]:
        stat = {"nrmse": 0.4, "vr": 0.65, "prediction_variance_ratio": 0.68}
        values = {family: stat for family in FAMILIES} | {"ARX": {"nrmse": 0.5}, "MEAN": {"nrmse": 1.0}}
        values["R2"] = {"nrmse": 0.55, "vr": 0.03, "prediction_variance_ratio": 0.02}
        quality = quality_rivals(values)
        require(all(quality.values()), WEAK, quality)
    elif name == CONTROL_IDS[4]:
        fixture = synthetic_fit()
        ranking = {"QICN": fixture["QICN"], "R1": fixture["R1"], "R2": 1.1, "R3": 1.2}
        result = decision(ranking, dict.fromkeys(FAMILIES, True), True)
        require(result["raw_ranking"] == MATCHES, "BLOCKED_CAMINO_A_CONTROL_WRONG_REASON")
        raise Blocked(result["verdict"], {**result, **fixture})
    else:
        raise Blocked("BLOCKED_CAMINO_A_UNKNOWN_CONTROL", name)
    return {"verdict": "CAMINO_A_CONTROL_UNEXPECTEDLY_PASSED", **FLAGS}
