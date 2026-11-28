"""Equal-shape nonlinear memory replacements for the frozen 4A estimators."""

import contextlib
import hashlib
import json

import numpy as np


PREDICTORS = ("QICN", "M1", "M2")


def check(condition, reason):
    if not condition:
        raise ValueError(reason)


def digest_arrays(arrays):
    h = hashlib.sha256()
    for value in arrays:
        normalized = np.ascontiguousarray(value, dtype="<f8")
        h.update(json.dumps(normalized.shape).encode("ascii") + b"\x00")
        h.update(normalized.tobytes())
    return h.hexdigest()


@contextlib.contextmanager
def replace(module, label, alternative):
    original = getattr(module, label)
    setattr(module, label, alternative)
    try:
        yield
    finally:
        setattr(module, label, original)


def memory_indices(channels, radii, family):
    slots = np.arange(channels * radii).reshape(channels, radii)
    if family == "M1":
        return np.roll(slots, 1, axis=1).ravel()
    if channels == 1:
        return slots[:, ::-1].ravel()
    return np.roll(slots, 1, axis=0).ravel()


def causal_input_view(u, outputs):
    """Expose only exogenous channels and their declared past samples."""
    available = u.shape[-1]
    time = np.arange(u.shape[0])
    return np.stack([u[np.maximum(0, time - i // available), :, i % available] for i in range(outputs)], axis=2)


def exogenous_features(u, outputs, scale, radii, gamma, envelope_clip, family):
    # The feature arity and step graph match the archived nonlinear port.
    yn = causal_input_view(u, outputs) / scale
    times, batches, channels = yn.shape
    delta = np.zeros_like(yn)
    delta[1:] = yn[1:] - yn[:-1]
    radii = np.asarray(radii, dtype=np.float64)
    order = memory_indices(outputs, len(radii), family)
    state = np.zeros((batches, channels, len(radii)))
    memories = np.zeros((times, batches, channels * len(radii)))
    envelope = np.empty((times, batches, 1))
    energy = np.mean(yn[0] ** 2, axis=1, keepdims=True)
    for t in range(times):
        if t:
            transported = state.reshape(batches, -1)[:, order].reshape(state.shape)
            state = np.clip(transported + delta[t, :, :, None], -radii, radii)
            memories[t] = state.reshape(batches, -1)
        energy = (1 - gamma) * energy + gamma * np.mean(yn[t] ** 2, axis=1, keepdims=True)
        envelope[t] = np.clip(energy, 0, envelope_clip)
    e = np.sqrt(envelope + 1e-4)
    active = e / (1 + e / 3)
    norm = np.sqrt(np.mean(yn ** 2, axis=2, keepdims=True) + 1e-6)
    direct = norm / (1 + norm / 3)
    return np.concatenate((yn, delta, yn * active, delta * active, yn * (active ** 2),
                           yn * direct, memories), axis=2)


def port_budget(plant, fit, series):
    states = plant["A"].shape[0]
    inputs = plant["B"].shape[1]
    outputs = plant["C"].shape[0]
    features, feature_inputs = fit["K_fb"].shape
    radii = len(fit["radii_y"])
    check(feature_inputs == inputs and features == outputs * (6 + radii), "BLOCKED_MEMORY_RIVAL_BUDGET")
    # Arithmetic count in the dense per-sample graph. Nonarithmetic projection
    # and two square roots have identical counts in all three paths.
    flops = outputs * radii + 11 * outputs + 12 + inputs * (2 * features - 1) + inputs
    flops += states * (2 * states - 1) + states * (2 * inputs - 1) + states
    flops += outputs * (2 * states - 1) + outputs * (2 * inputs - 1) + outputs
    return {"param_count": int(sum(plant[name].size for name in ("A", "B", "C", "D")) + fit["K_fb"].size + 1),
            "state_dim": states + 2 * outputs + outputs * radii + 1,
            "channels": {"input": inputs, "output": outputs}, "flops_per_step": flops,
            "comparisons_per_step": 2 * outputs * radii + 2, "square_roots_per_step": 2,
            "training_rows_sha256": series, "training_blocks_sha256": series}


def fit_port_models(core, module, u, y, balanced):
    config = module.FROZEN_CONFIG
    uy = digest_arrays([*u, *y])
    U, Y = np.stack(u, axis=1), np.stack(y, axis=1)
    weights = [1 / float(np.sqrt(np.mean(row ** 2))) for row in u] if balanced else None
    response = core.estimate_bla_frf(u, y, module.EXC_BINS, weights=weights)
    plant = core.fd_subspace_realize(response[module.EXC_BINS], module.FREQS_RAD,
                                    q=config["q_subspace"], nx=config["nx_total"])
    contraction = plant["contraction"]
    check(contraction.get("strictly_contractive") is True and float(contraction.get("q", contraction.get("q_lyapunov", 1))) < 1,
          "BLOCKED_MEMORY_RIVAL_STABILITY")
    common = {"n_init": module.N_INIT, "radii_y": config["lure_radii_y"],
              "gamma_env": config["lure_gamma_env"], "lam_rel": config["lure_lam_rel"],
              "env_clip": config["lure_env_clip"]}
    qicn = core.fit_qicn_lure_feedback(plant, U, Y, **common)
    equiv_budget = port_budget(plant, qicn, uy)
    fits = {"QICN": qicn}
    input_scale = float(np.std(U))
    check(input_scale > 0 and 0 <= common["gamma_env"] <= 1
          and common["env_clip"] > 0 and all(x > 0 for x in common["radii_y"]),
          "BLOCKED_MEMORY_RIVAL_STABILITY")
    for family in ("M1", "M2"):
        def features(trajectories, y_scale, radii_y, gamma_env, env_clip, variant=family):
            check(trajectories.shape[:2] == U[:-1].shape[:2], "BLOCKED_MEMORY_RIVAL_INPUTS")
            return exogenous_features(U[:-1], Y.shape[-1], input_scale, radii_y, gamma_env, env_clip, variant)

        with replace(core, "lure_feedback_features_seq", features):
            fit = core.fit_qicn_lure_feedback(plant, U, Y, **common)
        # One fitted scale per model. The alternate model measures it on its
        # input port instead of the archived oscillator output.
        fit["y_scale"] = input_scale
        check(port_budget(plant, fit, uy) == equiv_budget and np.isfinite(fit["K_fb"]).all(),
              "BLOCKED_MEMORY_RIVAL_BUDGET")
        fits[family] = fit
    arx = core.fit_arx_mimo(u, y, na=config["arx_na"], nb=config["arx_nb"],
                           t_start=module.N_INIT, lam_rel=config["arx_lam_rel"])
    receipt = {family: {"budget": equiv_budget,
                        "fit_sha256": digest_arrays([plant[key] for key in ("A", "B", "C", "D")]
                                                   + [fit["K_fb"], fit["y_scale"]]),
                        "plant_contraction": contraction,
                        "memory_certificate": "BOUNDED_PROJECTIONS_WITH_CONTRACTIVE_FEEDFORWARD_PLANT"
                        if family != "QICN" else "ORIGINAL_ARCHIVED_PLANT_CERTIFICATE"}
               for family, fit in fits.items()}
    return plant, fits, arx, receipt, np.mean(Y[module.N_INIT:], axis=(0, 1))


def port_predictions(core, plant, fits, arx, initializer, u, n_init, mean):
    check(u.ndim == 3 and initializer.shape[:2] == (n_init, u.shape[1]),
          "BLOCKED_MEMORY_RIVAL_INPUTS")
    check(np.isfinite(u).all() and np.isfinite(initializer).all(), "BLOCKED_MEMORY_RIVAL_INPUTS")
    qicn, stable = core.rollout_qicn_lure_closed_loop(plant, fits["QICN"], u, initializer, n_init=n_init)
    check(stable and np.isfinite(qicn).all(), "BLOCKED_ARCHIVED_QICN_ROLLOUT")
    result = {"QICN": qicn}
    A, B, C, D = (plant[name] for name in ("A", "B", "C", "D"))
    for family in ("M1", "M2"):
        fit = fits[family]
        features = exogenous_features(u[:-1], C.shape[0], fit["y_scale"], fit["radii_y"],
                                      fit["gamma_env"], fit["env_clip"], family)
        total_input = u.copy()
        total_input[1:] += features @ fit["K_fb"]
        initial = core.fit_x0_batch(A, B, C, D, total_input[:n_init], initializer)
        prediction = core.sim_ss_batch(A, B, C, D, total_input, initial)
        check(np.isfinite(prediction).all(), "BLOCKED_MEMORY_RIVAL_STABILITY")
        result[family] = prediction
    result["ARX"] = np.stack([core.rollout_arx_mimo(arx, u[:, i], initializer[:, i], n_init=n_init)
                              for i in range(u.shape[1])], axis=1)
    result["MEAN"] = np.broadcast_to(mean[None, None, :], result["QICN"].shape)
    return result


def joint_memory(q_rad, radii, family):
    output = np.zeros((len(q_rad), len(radii)))
    r = np.asarray(radii, dtype=np.float64)
    state = np.zeros(len(radii))
    order = memory_indices(1, len(radii), family)
    for i, change in enumerate(np.diff(q_rad), 1):
        state = np.clip(state[order] + change, -r, r)
        output[i] = state
    return output


def rbf_arithmetic(width, centers):
    # Normalize, form one squared norm, then form each squared distance
    # and exponent argument. The exponentials and comparisons are tallied separately.
    return 2 * width + (2 * width - 1) + centers * (2 * width + 3)


def robot_cost(first, second, radii, alphas, joints):
    arithmetic = comparisons = exponentials = 0
    for model in first:
        d, centers = model["mu"].size, model["ctr"].shape[0]
        arithmetic += 7 + len(radii) + 3 * (8 + len(radii)) * len(alphas)
        arithmetic += rbf_arithmetic(d, centers) + 2 * model["w"].size - 1
        comparisons += 2 * len(radii) + centers
        exponentials += centers
    group = second[0]
    width, centers = group["mu"].size, group["ctr"].shape[0]
    pairs = joints * (joints - 1) // 2
    arithmetic += 7 * joints + rbf_arithmetic(width, centers)
    arithmetic += 4 * pairs + 4 * joints ** 2 + 2 * joints
    arithmetic += joints * (2 * group["W"].shape[0] - 1) + joints
    return {"flops_per_step": arithmetic, "comparisons_per_step": comparisons + centers,
            "exponentials_per_step": exponentials + centers, "square_roots_per_step": 1,
            "trigonometric_calls_per_step": 6 * joints + 4 * pairs,
            "hyperbolic_tangent_calls_per_step": 4 * joints}


def robot_fit(module, core, u, y):
    config = module.FROZEN_CONFIG
    radii = config["pi_radii_rad"]
    alphas = config["leaky_alphas"]
    check(all(r > 0 for r in radii) and all(0 < a < 1 for a in alphas), "BLOCKED_MEMORY_RIVAL_STABILITY")
    identity = digest_arrays([*u, *y])
    result, receipts = {}, {}
    for family in PREDICTORS:
        operator = module.pi_stop_1d if family == "QICN" else lambda q, r, f=family: joint_memory(q, r, f)
        with replace(module, "pi_stop_1d", operator):
            first = module.fit_stage1_local(u, y)
            second = module.fit_stage2_nested(u, y, module.predict_stage1(first, u), [list(range(module.N_JOINTS))])
        arrays = [item[key] for item in first for key in ("mu", "sd", "ctr", "w")]
        arrays += [item[key] for item in second for key in ("mu", "sd", "ctr", "W")]
        joints = module.N_JOINTS
        budget = {"param_count": int(sum(item.size for item in arrays)),
                  "state_dim": joints * ((8 + len(radii)) * len(alphas) + len(radii) + 1),
                  "channels": {"input": u[0].shape[-1], "output": joints},
                  **robot_cost(first, second, radii, alphas, joints),
                  "training_rows_sha256": identity, "training_blocks_sha256": identity}
        receipts[family] = {"budget": budget, "fit_sha256": digest_arrays(arrays),
                            "memory_certificate": "BOUNDED_PROJECTIONS_AND_CONTRACTIVE_LEAKY_FILTERS",
                            "max_leaky_retention": max(alphas)}
        result[family] = (operator, first, second)
    check(all(receipt["budget"] == receipts["QICN"]["budget"] for receipt in receipts.values()),
          "BLOCKED_MEMORY_RIVAL_BUDGET")
    arx = core.fit_arx_mimo(u, y, na=config["arx_na"], nb=config["arx_nb"],
                           t_start=module.N_INIT, lam_rel=config["arx_lam_rel"])
    return result, arx, receipts, np.mean(np.vstack([x[module.N_INIT:] for x in y]), axis=0)


def robot_predictions(module, core, fitted, arx, u, observed_prefix, mean):
    result = {}
    for family, (operator, first, second) in fitted.items():
        with replace(module, "pi_stop_1d", operator):
            result[family] = module.predict_stage2_nested(module.predict_stage1(first, u), second, u)
    result["ARX"] = [core.rollout_arx_mimo(arx, x, y, n_init=module.N_INIT) for x, y in zip(u, observed_prefix)]
    result["MEAN"] = [np.broadcast_to(mean[None, :], (len(x), len(mean))) for x in u]
    check(all(np.isfinite(x).all() for y in result.values() for x in y), "BLOCKED_MEMORY_RIVAL_STABILITY")
    return result
