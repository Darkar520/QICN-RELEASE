"""Frozen waveform schedule and independent, bounded synthetic acquisition."""

import hashlib
import numpy as np

from opcion1_models import FLAGS, RADIUS, batches, rollout, truth_weights
from trained_closed_loop_rivals import require


REGIMES = ("S", "C1", "C2")
DWELL = (8, 32, 128, 256)
CAUSAL = ("sham", "erase", "transplant", "sham_off", "erase_off", "off_target_switch", "intact_reference")
NAMES = (*CAUSAL, "dwell", "r_fast", "r_slow")
PERIOD = 0.01
NOISE = 0.00002
REFERENCE = {"sham": "sham", "erase": "sham", "transplant": "transplant", "sham_off": "sham_off",
             "erase_off": "sham_off", "off_target_switch": "sham", "intact_reference": "sham"}
EFFECTS = (("erasure_drop", "erase", "sham"), ("transplant_gain", "erase", "transplant"),
           ("plasticity_off_erasure_drop", "erase_off", "sham_off"))
EQUIV = (("sham_equivalence", "sham", "intact_reference"), ("off_target_equivalence", "off_target_switch", "sham"))
CONTRASTS = tuple(row[0] for row in (*EFFECTS, *EQUIV)) + ("D", "R", "D_plus_R")
ENDPOINTS = np.array([[0., 0.], [0.195, 0.080], [-0.135, -0.075], [0.105, 0.060], [0., 0.]])


def draw(*parts):
    token = hashlib.sha256((":".join(("qicn.opcion1.v1", *map(str, parts)))).encode()).digest()
    return np.random.default_rng(int.from_bytes(token[:16], "big"))


def waveform(arm, polarity, amplitude):
    scale = amplitude * polarity
    state = np.r_[np.zeros(2), scale * np.array([0.105, 0.081]), np.zeros(2)]
    if arm == "dwell":
        window = [40 + t + i for t in DWELL for i in range(3)]
        drive = np.zeros((max(window) + 1, 2))
        drive[:16] = scale * np.array([0.150, 0.080])
    elif arm in ("r_fast", "r_slow"):
        duration = 3 if arm == "r_fast" else 12
        pieces, indices = [], []
        for start, stop in zip(ENDPOINTS[:-1], ENDPOINTS[1:], strict=True):
            divider = np.arange(1, duration + 1)[:, None] / duration
            pieces.extend([start + divider * (stop - start), np.broadcast_to(stop, (24, 2))])
            indices.append(sum(len(x) for x in pieces) - 1)
        window = np.repeat(indices, 3).tolist()
        drive = scale * np.concatenate(pieces)
    else:
        require(arm in CAUSAL, "BLOCKED_PROTOCOL_DESIGN")
        drive = np.column_stack((np.repeat(0.010 * scale, 12), 0.003 * polarity * (-1.) ** np.arange(12)))
        if arm in ("erase", "erase_off"):
            state[2:4] = 0
        if arm == "transplant":
            state[2:4] *= -1
        if arm in ("erase_off", "sham_off"):
            drive[:, 1] = 0
        if arm == "off_target_switch":
            drive[:, 1] += 0.0004
        window = np.repeat([2, 3, 4], 4).tolist()
    return state.tolist(), drive.tolist(), window


def specimens(regime, stream, count):
    require(regime in REGIMES and stream in ("train", "validation", "instrument", "pilot", "reserve"),
            "BLOCKED_PROTOCOL_DESIGN")
    rows, groups = [], []
    for index in range(count):
        ident = f"{regime}:{stream}:{index}"
        rng = draw("geometry", ident)
        sign = -1 if rng.integers(2) == 0 else 1
        gain = rng.uniform(.97, 1.)
        arm_ids = {}
        for arm in NAMES:
            initial, drive, window = waveform(arm, sign, gain)
            identifier = f"{ident}:{arm}"
            arm_ids[arm] = identifier
            rows.append({"id": identifier, "initial": initial, "drive": drive, "window": window})
        groups.append({"id": ident, "sign": sign, "arms": arm_ids})
    return rows, groups


def competence(regime, stream, count):
    require(regime in REGIMES and stream in ("short-train", "short-diagnostic"), "BLOCKED_PROTOCOL_DESIGN")
    rows, groups = [], []
    for index in range(count):
        ident = f"{regime}:{stream}:{index}"
        group = {"id": ident, "sign": 1, "arms": {}}
        for arm in NAMES:
            identifier = f"{ident}:{arm}"
            rng = draw("short-geometry", identifier)
            initial = np.r_[np.zeros(2), rng.choice([-1, 1], 2) * rng.uniform(.055, .118, 2), np.zeros(2)]
            drive = np.repeat(rng.uniform(-.195, .195, (5, 2)), 4, axis=0)
            rows.append({"id": identifier, "initial": initial.tolist(), "drive": drive.tolist(),
                         "window": list(range(4, 16))})
            group["arms"][arm] = identifier
        groups.append(group)
    return rows, groups


def within_limits(maxima):
    limits = {"input": 0.20, "state": 0.35, "sensor": 0.25, "memory": RADIUS}
    require(all(maxima[key] <= bound for key, bound in limits.items())
            and 0 <= maxima["signal_min"] <= maxima["signal_max"] <= 1, "BLOCKED_PHYSICAL_DOMAIN", maxima)


def acquire(plant, regime, rows, groups, stream, full=False):
    family, true_w = truth_weights(regime)
    observations, geometry, raw = {}, {}, {}
    maxima = dict(input=0., state=0., sensor=0., memory=0., signal_min=1., signal_max=0.)
    for batch in batches(rows):
        _, _, _, _, _, traces = rollout(plant, family, true_w, batch, physical=True)
        x, y, mem, signal = traces
        require(all(np.isfinite(v).all() for v in (*traces, batch.drive)), "BLOCKED_PHYSICAL_DOMAIN")
        for key, data in (("input", batch.drive), ("state", x), ("sensor", y), ("memory", mem)):
            maxima[key] = max(maxima[key], float(np.max(np.abs(data))))
        for i, identifier in enumerate(batch.ids):
            error = draw("instrument-noise", regime, stream, identifier).uniform(-NOISE, NOISE, len(signal))
            noisy = signal[:, i] + error
            maxima["signal_min"] = min(maxima["signal_min"], float(np.min(noisy)))
            maxima["signal_max"] = max(maxima["signal_max"], float(np.max(noisy)))
            observations[identifier] = noisy[batch.window].tolist()
            if full:
                raw[identifier] = noisy
            if len(signal) in (108, 144):
                cuts = np.unique(batch.window)
                geometry[identifier] = (y[cuts, i, :], mem[cuts, i, :], y[:, i, 0])
            elif len(signal) == 299:
                late = slice(40 + DWELL[0], None)
                geometry[identifier] = float(np.max(np.ptp(mem[late, i, :] - y[late, i, :], axis=0)))
    within_limits(maxima)
    paired = []
    for group in groups if not stream.startswith("short-") else []:
        arms, sign = group["arms"], group["sign"]
        fast, slow = (geometry[arms[key]] for key in ("r_fast", "r_slow"))
        eq = float(np.max(np.abs(fast[0] - slow[0])))
        disparity = float(np.max(np.abs(np.asarray(observations[arms["r_fast"]])
                                         - observations[arms["r_slow"]])))
        bound = all(sign * values[1][0, 0] == RADIUS and
                    np.max(np.abs(values[1][1:3, 0])) < RADIUS for values in (fast, slow))
        monotonic_violation = 0.
        for record in (fast, slow):
            sensor = record[2]
            for i, chunk in enumerate(np.split(sensor, 4)):
                changes = sign * (-1) ** i * np.diff(chunk, prepend=sensor[i * len(chunk) - 1] if i else 0.)
                monotonic_violation = max(monotonic_violation, float(np.max(-changes)))
        conserved = geometry[arms["dwell"]]
        if regime == "S":
            require(bound and eq <= 1e-6 and monotonic_violation <= 1e-10 and conserved <= 1e-12,
                    "BLOCKED_PHYSICAL_REVERSAL_GEOMETRY",
                    {"block": group["id"], "boundary_and_minor_loop": bound, "sensor_endpoint_gap": eq,
                     "sensor_monotone_violation": monotonic_violation, "dwell_invariant_span": conserved})
        paired.append({"id": group["id"], "boundary_then_interior": bound, "sensor_endpoint_gap": eq,
                       "sensor_monotone_violation": monotonic_violation, "signal_speed_gap_V": disparity,
                       "dwell_invariant_span": conserved})
    return observations, {"physical_maxima": maxima, "per_block": paired, **FLAGS}, raw


def with_values(rows, observed):
    return [{**row, "values": observed[row["id"]]} for row in rows]
