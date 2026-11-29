"""Frozen input histories, memory interventions and high-gain box certificate."""

from fractions import Fraction as F
import hashlib

import numpy as np

from analysis import robust_certificate
from trained_closed_loop_rivals import Blocked, require

FLAGS = dict(evidence_label="synthetic_dry_run", external_support_certified=False, external_holdout_used=False)
RADIUS = 1 / 8
NOISE = 2e-5
DWELLS = (8, 32, 128, 256)
CAUSAL = ("sham", "erase", "transplant", "sham_off", "erase_off", "off_target_switch", "intact_reference")
D2 = ("pos_weak", "pos_strong", "neg_weak", "neg_strong")
R2 = ("r_fast", "r_slow")
ARMS = (*CAUSAL, *D2, *R2)


def source(*parts):
    message = "|".join(map(str, ("camino2.1", *parts))).encode()
    return np.random.default_rng(int.from_bytes(hashlib.sha256(message).digest()[:16], "big"))


def physical_model():
    identity = np.eye(2)
    laplacian = np.array([[1, -1], [-1, 1]])
    boxes = {key: {"nominal": value.tolist(), "delta": (delta * identity).tolist()}
             for key, value, delta in (("A", identity / 8, 1/1024), ("B", 2 * identity, 1/1024),
                                       ("C", identity, 1/1024), ("direct", identity / 32, 0),
                                       ("stop_weights", laplacian / 256, 0))}
    return {"boxes": boxes, "domain": {"state_radius": [.5]*2, "input_radius": [.2]*2,
            "output_radius": [17/32]*2, "stop_radii": [RADIUS]*2}, "search_power": 8,
            "impulse_terms": 24, "phase": {"tolerance_rad": .02}, "reset": {"target": [0, 0],
            "tolerance": .001, "increments": [[.4,.4],[-.125,-.125]], "sensor_indices": [0,1],
            "delta_increment": [[.00001]*2,[.00001]*2]}, **FLAGS}


def certificate():
    data = robust_certificate(physical_model())["certificate"]
    # The closed linear part is diagonal even at independent box corners.
    q = F(1,8)+F(1,1024)+(2+F(1,1024))*(1+F(1,1024))/32
    lower = 1-q*q
    require(lower > 0 and data["margin_lower"] > 0, "BLOCKED_CAMINO2_STABILITY")
    return {**data, "quadratic_storage": "x^T x", "linear_decay_lower": lower,
            "scope_lyapunov": "linear plant with frozen memory input", **FLAGS}


def waveform(arm, sign, scale):
    """One ordered trial. Event 1 erases m. Event 2 transplants from the mirrored donor."""
    if arm in R2:
        ramp = 3 if arm == "r_fast" else 12
        endpoints = (0, .195, -.195, -.140, -.165, -.140, .050, 0)
        segments = [np.r_[np.linspace(a,b,ramp+1)[1:], np.full(24,b)]
                    for a,b in zip(endpoints[:-1],endpoints[1:])]
        drive = np.asarray(np.concatenate(segments))[:,None] * np.ones((1,2))
        ends = (ramp+24)*np.arange(1,8)-1
        # Equal weight at every physical extremum; keep the unreplicated vector.
        window = ends
    elif arm in D2:
        amp = .17 if arm.endswith("weak") else .195
        polarity = 1 if arm.startswith("pos") else -1
        window = np.array([48+t+i for t in DWELLS for i in range(3)])
        drive = np.zeros((int(max(window))+1, 2))
        drive[:24] = polarity * amp
    else:
        require(arm in CAUSAL, "BLOCKED_CAMINO2_DESIGN")
        drive = np.zeros((60,2))
        drive[:24] = .195
        drive[48:,0] = .010
        if arm not in ("sham_off","erase_off"):
            drive[48:,1] = .003*(-1.)**np.arange(12)
        if arm == "off_target_switch":
            drive[48:,1] += .0004
        window = np.array([50,51,52])
    events = np.zeros(len(drive), np.int32)
    if arm in ("erase","erase_off","transplant"):
        events[48] = 2 if arm == "transplant" else 1
    return sign*scale*drive, window, events


def geometry(drive):
    x = np.zeros(2)
    memory, previous = x.copy(), x.copy()
    rows = []
    feedback = np.array([[1,-1],[-1,1]]) / 128
    for u in drive:
        sensor = x.copy()
        memory = np.clip(memory + (sensor - previous), -RADIUS, RADIUS)
        rows.append(np.r_[sensor, memory])
        x = 3*x/16 + 2*u + feedback@memory
        previous = sensor
    return np.array(rows)


def audit_geometry():
    maxima, minima, rate_gaps, residuals = [], [], [], []
    for scale in (.98, 1.):
        for sign in (-1,1):
            peaks = {}
            for arm in (*D2,*R2):
                drive, win, _ = waveform(arm,sign,scale)
                trace = geometry(drive)
                require(np.abs(drive).max() <= .2 and np.abs(trace[:,:2]).max() <= .5,
                        "BLOCKED_CAMINO2_PHYSICAL_DOMAIN")
                if arm in D2:
                    polarity = sign * (1 if arm.startswith("pos") else -1)
                    maxima.append(float(np.max(polarity*trace[:24,0])))
                    require(maxima[-1] >= 3*RADIUS and np.max(polarity*trace[:,2]) == RADIUS,
                            "BLOCKED_CAMINO2_ENDOGENOUS_SATURATION")
                    residuals.append(float(np.abs(trace[win,2] + polarity*RADIUS).max()))
                else:
                    peaks[arm] = trace[win]
                    mem = sign*trace[win,2]
                    require(mem[0]==RADIUS and mem[1]==-RADIUS and np.all(np.abs(mem[2:5])<RADIUS)
                            and abs(mem[2]-mem[4])<1e-10, "BLOCKED_CAMINO2_MINOR_LOOP")
                    minima.append(float(min(RADIUS-np.abs(mem[2:5]))))
            rate_gaps.append(float(np.max(np.abs(peaks[R2[0]]-peaks[R2[1]]))))
    require(max(rate_gaps)<1e-6 and max(residuals)<1e-10, "BLOCKED_CAMINO2_PHYSICAL_DOMAIN")
    return {"minimum_peak_V": min(maxima), "maximum_rate_gap_V": max(rate_gaps),
            "maximum_dwell_residual_V": max(residuals), "minimum_minor_loop_clearance_V": min(minima),
            "initial_state": [0]*6, **FLAGS}
