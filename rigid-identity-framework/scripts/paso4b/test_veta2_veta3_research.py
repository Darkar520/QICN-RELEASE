"""BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false · internal_synthetic_controlled_experiment"""
import sys
if sys.flags.no_site:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)

import json
from pathlib import Path
import subprocess

import run_veta2_veta3_experiments as research
from run_veta2_veta3_experiments import np, check, TOL


def guards():
    runner = Path(research.__file__)
    for file in (Path(__file__), runner):
        guard = subprocess.run([sys.executable, "-S", "-B", str(file)], capture_output=True)
        check(guard.returncode == 2 and guard.stdout.splitlines() == [b"BLOCKED_PYTHON_ENV"]
              and not guard.stderr, "F10")
    for field in ("m0", "future_energy"):
        leak = subprocess.run([sys.executable, "-B", str(runner), "--leak", field], capture_output=True)
        check(leak.returncode == 2 and leak.stdout.splitlines() == [b"BLOCKED_PROBED_TARGET_LEAK"]
              and not leak.stderr, "target injection")


def controls():
    guards()
    r = research.experiment()
    geo = r["geometry"]
    check(geo["box"] == geo["exact_lens"] == 0 and geo["lens"] < TOL, "A1/A2")
    check(geo["stadium_local"] == 0 and geo["stadium_global"] > .4, "A4")
    check(len(geo["curves"]) == 6, "geometries")
    for curve in geo["curves"]:
        ds = np.array(curve["diameters"])
        check(len(ds) == 21 and np.all(ds > 0), "A3 sample")
        check(np.all(ds <= 2*curve["rate"]**np.arange(21)+TOL), "A5 envelope")
    # Independent exact formula for the ball on a ray and an interior fixed point.
    sample = np.array([[3., 4.], [.25, .25]])
    np.testing.assert_allclose(research.ellipsoid(sample, np.ones(2)), [[.6, .8], [.25, .25]])
    check(r["lesion"]["loss"] == [0, 0] and r["lesion"]["gap"] == .25, "lesion")
    check(len(r["runs"]) == 6, "seed grid")
    for run in r["runs"]:
        for split in ("train", "test"):
            d = run[split]
            check(d["Emax"] < .125 and d["peak"] < 1 and d["residual"] < TOL, "elasticity")
            check(d["reset_min"] > d["Esat"] and d["final_gap"] == 0
                  and d["weight_max"] < TOL, "reversal")
        check(len(run["rows"]) == 16, "model grid")
        for row in run["rows"]:
            if "trained" in row:
                check(row["trained"] < row["initial"], "training")
            if row["model"].startswith("sae"):
                check(0 < row["l0"] <= int(row["model"][-1]), "support")
            for target, (mse, maximum) in research.FLOORS.items():
                a = row[target]
                if "Lhat" in row:
                    check(a["secant"] <= row["Lhat"]+TOL, "spectral envelope")
                if row["regime"] in ("passive", "erased_initial"):
                    check(a["mse"]+TOL >= mse and a["maximum"]+TOL >= maximum, "floors")
                elif row["regime"] == "post":
                    check(a["mse"] < mse/100 and a["maximum"] < maximum/100, "post reset")
                elif row["model"] == "ridge" and target == "memory":
                    check(a["maximum"] < 1e-6, "injective")
    for seed in r["near"]:
        for obs in seed["observations"]:
            check(obs["error"] < .01 and obs["required"] <= obs["Lhat"]+TOL, "near pair")
    return {"verdict": "VETA2_VETA3_CONTROLS_PASS", "boundary": research.BOUNDARY,
            "runs": len(r["runs"]), "rows": sum(len(t["rows"]) for t in r["runs"]),
            "external_support_certified": False, "external_holdout_used": False,
            "human_review_signed": False}


if __name__ == "__main__":
    print(json.dumps(controls(), ensure_ascii=False))
