"""BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false"""
import sys
if sys.flags.no_site:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)

import os
for library in ("OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS", "OMP_NUM_THREADS", "BLIS_NUM_THREADS"):
    os.environ[library] = "1"

import hashlib
import json
from pathlib import Path
import subprocess
import tempfile

import run_veta1_experiments as runs
from m3_emps_integrator_models import (
    N, POLICY, SEEDS, TOL, Blocked, Plant, budget, np, predict, pure_disp, require,
)

RUNNER = Path(runs.__file__)


def invoke(*args, script=RUNNER, status=0, env=None, no_site=False):
    cmd = [sys.executable] + (["-S"] if no_site else []) + ["-B", str(script), *map(str, args)]
    child = subprocess.run(cmd, capture_output=True, env=env)
    require(child.returncode == status and not child.stderr,
            f"{script.name} {args} returned {child.returncode} {child.stderr!r}")
    return child.stdout


def guards():
    for script in (RUNNER, Path(__file__)):
        require(invoke(script=script, status=2, no_site=True).splitlines() ==
                [b"BLOCKED_PYTHON_ENV"], "F10")
    controls = {"future": "BLOCKED_VETA1_FUTURE_LEAK", "params": "BLOCKED_BUDGET_EXCEEDED",
                "ops": "BLOCKED_BUDGET_EXCEEDED", "alpha": "BLOCKED_PASSIVITY",
                "prox": "BLOCKED_PASSIVITY"}
    for key, expected in controls.items():
        require(invoke("--negative", key, status=2).splitlines() == [expected.encode()], key)
    with tempfile.TemporaryDirectory() as temp:
        path = Path(temp)/"EMPS.zip"
        path.write_bytes(b"not the official EMPS archive")
        for args, env in [(("--emps-zip", path), None),
                          ((), dict(os.environ, QICN_EMPS_DATA_DIR=temp)),
                          (("--sma-file", path, "--dry-run"), None)]:
            require(invoke(*args, status=2, env=env).splitlines() ==
                    [b"BLOCKED_EXTERNAL_DATA_SHA256"], "digest before evaluation")
    return controls


def solver():
    rng = np.random.default_rng(271)
    for case in range(128):
        r = rng.uniform(.01, 1., 4)
        a = rng.random(4)
        m = rng.uniform(-r, r)
        if case % 4 == 0:
            m = r.copy()  # tied breakpoints
        slope = 2+rng.random()
        d = (r[1]-m[1]) if case % 3 == 0 else rng.uniform(-3, 3)
        rhs = slope*d+a @ np.clip(m+d, -r, r)
        require(abs(pure_disp(r, a, m, slope, rhs)-d) <= TOL, "M3 inverse")
    P = Plant(r, a, .4)
    try:
        predict(P, np.zeros(40), np.zeros(N+1))
    except Blocked as err:
        require(str(err) == "BLOCKED_VETA1_FUTURE_LEAK", "prefix verdict")
    else:
        raise AssertionError("accepted oversized prefix")
    require(not runs.admission([dict(vr=.5)], {"one": (0., 51.)}), "M3 gate equality")
    require(not runs.admission([dict(vr=.8)], {"one": (0., 50.)}), "history gate equality")
    require(not runs.admission([dict(vr=.9)], runs.HISTORICAL), "frozen failures")
    require(runs.admission([dict(vr=.8)], {"one": (0., 51.)}), "reachable admission")


def validate(data):
    require(data["policy"] == POLICY and not any(data[k] for k in
            ("external_support_certified", "human_review_signed", "external_holdout_used")), "scope")
    emps = data["emps"]
    require(emps["label"] == runs.DRY and len(emps["scores"]) == 6 and
            emps["emps_external_status"] == "DEFERRED_EXTERNAL_ARCHIVE_NOT_MOUNTED", "fixture")
    require(emps["gate"] == "BLOCKED_EMPS_IN_DISTRIBUTION" and not emps["pulses_opened"]
            and not emps["pulse_scores"] and emps["scope"] == "NO_POSITION_INTEGRATOR_CERTIFIED"
            and set(emps["historical_failures"]) == {"R_gru", "R_narx"}, "sealed")
    require(max(emps["fixture_peak_residual_excess_lyapunov"]) <= TOL, "exact observer")
    require({(s["seed"], s["mode"]) for s in emps["scores"]} ==
            {(s, m) for s in SEEDS for m in ("M4", "random")}, "M3 design")
    for row in emps["scores"]:
        require(max(row["proximal_abs"], row["passivity_excess"], row["observer_excess"]) <= TOL
                and min(row["reversal_legs"]) > 0 and min(row["weights"]) >= 0, "M3 monitors")
    noise = data["noise"]
    require(noise["undersaturated"] == [-.5, .5], "short pulse")
    require(len(noise["rows"]) == 48 and len(noise["training"]) == 12, "M4 grid")
    for p in noise["shortfall"]:
        require(abs(p["residual"]-p["bound"]) < TOL and
                p["loading_max"] <= p["bound"]+TOL, "residual bias")
    for q in noise["rows"]:
        require(abs(q["midpoint_residual"]-q["eps"]) <= TOL and
                abs(q["midpoint_risk"]-4*q["eps"]) <= TOL, "two points")
        require(abs(q["support_error"]-q["support_bound"]) <= TOL, "support")
        if q["valid"]:
            require(q["error"] <= q["upper"]+TOL and abs(q["worst"]-q["upper"]) <= TOL
                    and abs(q["bias"]) <= TOL, "M4")
        else:
            require(abs(q["bias"]-10/3) <= TOL and q["error"] > q["upper"], "merged thresholds")
    for q in noise["training"]:
        require(q["M4"]["init_max"] <= 4*q["eps"]/.8+TOL, "structured init")
    multi = data["multirate"]
    require(len(multi["scores"]) == 168 and len(multi["fits"]) == 24, "rival grid")
    require(multi["first_half_pause"] == 7, "first certified pause")
    for f in [emps, *multi["fits"], *noise["training"]]:
        budget(f["params"], f["ops_per_step"])
        require(f["taps_shared"] == 0 and f["prefix"] == N, "budget contract")
    for f in multi["fits"]:
        require(f["final"] < f["start"] and 0 < f["iterations"] <= 60, "rival training")
    for c in multi["controls"]:
        if "k" in c:
            require(c["persistent"] == 0. and abs(c["actual"]-c["calibrated"]) <= TOL and
                    c["actual"]+TOL >= c["bound"], "pause")
            if c["k"] == 0:
                require(c["actual"] == 0., "one step match")
            for s in multi["scores"]:
                if s["model"] == "R_leaky" and s["d"] == c["d"] and s["protocol"] == "pause_"+str(c["k"]):
                    require(s["maximum"]+TOL >= c["bound"], "trained geometric decay")
        else:
            require(c["static_floor"] >= 1-TOL and c["grid_best_max"] >= c["threshold_floor"]-TOL
                    and c["trace"][2] == c["trace"][4], "nested")
    require(max(data["gradients"].values()) < 1e-5, "derivatives")


def main():
    controls = guards()
    solver()
    first = invoke("--dry-run")
    require(first == invoke("--dry-run"), "byte reproducibility")
    data = json.loads(first)
    validate(data)
    return dict(verdict="VETA1_CONTROLS_PASS", policy=POLICY, controls=controls, f10=2,
                deterministic=True, fixture=runs.DRY, direct_runs=2, m3_rows=6, m4_rows=48,
                rival_fits=24, rival_rows=168, gradient_max=max(data["gradients"].values()),
                json_sha256=hashlib.sha256(first).hexdigest(), external_support_certified=False,
                external_holdout_used=False, human_review_signed=False)


if __name__ == "__main__":
    print(json.dumps(main(), sort_keys=True))
