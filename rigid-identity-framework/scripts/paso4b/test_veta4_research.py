"""BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false"""
import sys

if sys.flags.no_site:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)

import hashlib
import json
from pathlib import Path
import subprocess

import run_veta4_experiments as runs
from run_veta4_experiments import B, BOUNDARY, SEEDS, TOL, Fraction, np, require

PROGRAM = Path(runs.__file__)
CONTROLS = {"m0": "BLOCKED_VETA4_TARGET_LEAK", "absolute": "BLOCKED_VETA4_TARGET_LEAK",
            "dense": "BLOCKED_VETA4_SPARSITY_VIOLATION"}


def invoke(*args, file=PROGRAM, expected=None, no_site=False):
    cmd = [sys.executable] + (["-S"] if no_site else []) + ["-B", str(file), *args]
    child = subprocess.run(cmd, capture_output=True)
    require(child.returncode == (2 if expected else 0) and not child.stderr,
            f"{file.name} {args} {child.returncode} {child.stderr!r}")
    if expected:
        require(child.stdout.splitlines() == [expected.encode()], f"guard {args}")
    return child.stdout


def validate(data):
    require(all(data[k] == v for k, v in BOUNDARY.items()) and
            data["fixture"] == "synthetic_stop_bank", "scope")
    require([r["L"] for r in data["A"]] == [1., .25, .0625, .01], "geometry grid")
    for r in data["A"]:
        L = Fraction(str(r["L"]))
        d = Fraction(str(r["impulses"][0][0]))
        loss = Fraction(r["rational_upper"])
        require(r["points"] == 12481 and r["trials"] == 400 and
                (d - 2*L - 2)**2 * L == 1 and loss * (d-2*L-1)**2 == 1 and
                0 < r["width"] <= float(loss) < L and abs(r["scaled"]-1) < TOL and
                0 <= r["d3"] < TOL < r["d2"] and r["certified_d3"] == 0, "stadium")
    grid = {(n, i/4, s) for n in (1, 4) for i in range(5) for s in SEEDS}
    require(len(data["B1"]) == len(grid) and
            {(r["n"], r["ratio"], r["seed"]) for r in data["B1"]} == grid, "bank grid")
    for r in data["B1"]:
        D = np.array(r["erased"])
        require(D.shape == (r["n"],) and np.all(np.abs(D - 2*r["ratio"]) < TOL) and
                r["absolute_error"] < TOL and r["absolute_erased"] == [0.] * len(D),
                "port or absolute control")
        require(set(r["errors"]) == {"mlp", "ridge", "analytic"}, "missing estimator")
        for name, values in r["errors"].items():
            err = np.array(values)
            slack = 2*err + D - 2
            require(err.shape == D.shape and np.all(np.isfinite(err)) and np.min(slack) >= -TOL,
                    name)
            if name == "analytic":
                require(np.max(np.abs(slack)) < TOL, "minimax attainment")
    require([r["seed"] for r in data["B2"]] == list(SEEDS), "sparse grid")
    for r in data["B2"]:
        require(r["optimal"] == r["hard"] == B and abs(r["sharp"]-np.sqrt(2)*B) < TOL and
                r["single"] == 0., "exact and continuous optima")
        for head in ("relu", "top1"):
            fit = r[head]
            require(0 < fit["switch"] < 1 and fit["tie_residual"] < TOL and
                    fit["error"] >= r["sharp"] - TOL and fit["gap"] > 0 and
                    abs(fit["error"] - B - fit["gap"]) < TOL, head)


def check_identities():
    # Compare the pruned Euclidean diameter with exhaustive pairs on small clouds.
    rng = np.random.default_rng(29)
    for scale in (0., .01, 1., 10.):
        cloud = runs.project(scale*rng.normal(size=(97, 2)), .25)
        brute = np.linalg.norm(cloud[:, None, :] - cloud, axis=2).max()
        require(abs(runs.diameter(cloud)-brute) < TOL, "diameter pruning")
    # Two-point adversary under reversals, overshoot and the zero horizon.
    for drive in ([0.], [0., -.5, .5], [0., 1., -2., 3.], [0., .25, -.5, .125]):
        w = max(0., 2 - np.ptp(drive))
        for sigma in (0., .125, .75, 2.):
            gap = min(2., w+2*sigma)
            a = -1-min(drive) if w else 0.
            p = min(a, 1-gap)
            initial = np.array([-1., 1., p, p+gap])
            m = initial
            for step in np.diff(drive):
                m = np.clip(m+step, -1., 1.)
                require(abs(np.diff((m-initial)[2:]).item()) <= 2*sigma+TOL, "noisy pair")
            require(abs(m[1]-m[0]-w) < TOL, "width")


if __name__ == "__main__":
    for script in (PROGRAM, Path(__file__)):
        invoke(file=script, no_site=True, expected="BLOCKED_PYTHON_ENV")
    for key, code in CONTROLS.items():
        invoke("--negative", key, expected=code)
    check_identities()
    raw = invoke()
    require(raw == invoke(), "non-deterministic JSON")
    data = json.loads(raw)
    validate(data)
    print(json.dumps(dict(**BOUNDARY, verdict="VETA4_CONTROLS_PASS", controls=CONTROLS,
                          deterministic=True, direct_runs=2, f10=2, fixture=data["fixture"],
                          rows=[len(data[key]) for key in ("A", "B1", "B2")],
                          json_sha256=hashlib.sha256(raw).hexdigest()), sort_keys=True))
