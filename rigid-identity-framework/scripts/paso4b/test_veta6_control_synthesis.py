"""BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false"""
import sys

if sys.flags.no_site:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)

import hashlib
import itertools
import json
import os
from pathlib import Path
import subprocess

for backend in ("OPENBLAS", "MKL", "OMP", "BLIS", "VECLIB_MAXIMUM", "NUMEXPR"):
    os.environ[backend + "_NUM_THREADS"] = "1"
try:
    import numpy as np
    import scipy.linalg
except ImportError:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2) from None

HERE = Path(__file__).resolve()
RUN = HERE.with_name("run_veta6_control_synthesis.py")
FLAGS = dict(policy=__doc__, external_support_certified=False, external_holdout_used=False,
             human_review_signed=False, evidence="internal_synthetic_controlled_experiment")
FAILURES = dict(box="BLOCKED_VETA6_BOX", schur="BLOCKED_VETA6_SCHUR", energy="BLOCKED_VETA6_ENERGY",
                plant="BLOCKED_VETA6_LEAK", m0="BLOCKED_VETA6_LEAK", fir="BLOCKED_VETA6_FIR",
                params="BLOCKED_VETA6_BUDGET", ops="BLOCKED_VETA6_BUDGET")
TOL = 1e-11


def require(ok):
    if not ok:
        raise AssertionError("Veta 6 control failed")


def invoke(file, *args, blocked=None, isolated=False):
    cmd = [sys.executable] + (["-S"] if isolated else []) + ["-B", str(file), *args]
    result = subprocess.run(cmd, capture_output=True, check=False, timeout=120)
    require(not result.stderr and result.returncode == (2 if blocked else 0))
    if blocked:
        require(result.stdout.decode().splitlines() == [blocked])
    return result.stdout


def verify(data):
    require(all(data[k] == v for k, v in FLAGS.items()) and data["fixture"] == "uncertain_force_bank")
    require([(d["k"], d["H"], d["exit"]["first"]) for d in data["D1"]] ==
            [(2, 1, 43), (2, 2, 69), (4, 1, 43), (4, 2, 57)])
    for row in data["D1"]:
        k, B, p, K = row["k"], row["B"], .99**2, 3*(1-.99**2)
        r = np.arange(1, k+1)/k
        margin = 1-K/2-p+B*np.average(r/3-r*r/18, weights=r)
        require(abs(row["margin"]-margin) < TOL and margin > 0)
        cap = 4.5/(K+p+B+margin)
        require(abs(row["Emax"]-cap) < TOL and 0 < row["Vmax"] < cap)
        ell, vmax, radius = row["ell"], row["Vmax"], row["R"]
        require(0 < ell and ell*(9*(1-p)**2+2*K*p) <= margin/2)
        require(ell*(9*p*p+2*K*p) <= p/2 and 0 < row["q"] < 1)
        residual = ell*(1.5*(5*B*np.average(r, weights=r))**2+K*B*np.average(r*r, weights=r))
        require(residual+(.5/margin+9*ell)*radius**2 <= 2*K*ell*vmax+TOL)
        require(vmax+.5/margin*radius**2 <= cap+TOL)
        require(abs(row["exit"]["step"]) > 3 and len(row["below"]) == 2)
        require(abs(row["below"][1]["paid"]-cap) < TOL)
        for run in row["below"]+[row["persistent"]]:
            require(run["first"] is None and run["peak"] <= 3 and run["excess"] < TOL)
        lo, hi = row["bracket"]
        require(row["safe"] < lo < hi < .24 and hi-lo < 4e-9)
        require(row["resources"] == [10+2*k, 8*k*k+40*k+64])
    d = data["D2"]
    require(0 < d["gain"] <= 1 and d["excess"] < TOL and d["difference"] == 1 and d["fir"] == -.5)
    one, five = d["cycles"]
    require([one["B"], five["B"]] == [1., 5.] and one["input2"] == five["input2"] == 33.53125)
    require(one["last6"] == [0.]*6 and one["tail2"] == [9.765625]*3)
    require(five["first6"] == five["last6"] == [9.375, -.3125, -.3125, -9.375, .3125, .3125])
    require(five["tail2"] == [176.171875*i for i in (1, 16, 64)])
    design = data["design"]
    require(design["B"] == .001 and design["Emax"] > 0 and 0 < design["eta"] < design["margin"])
    a = 1-.10011/2-.95001+.001*(.5/4-.25/32)-design["eta"]
    g = design["g"]
    require(a*g > .25 and min(design["eig"]) > 0)
    require(np.allclose(np.linalg.eigvalsh([[a, -.5], [-.5, g]]), design["eig"], rtol=0, atol=TOL))
    require(design["xi"] == .00518 and abs(design["ceiling"]-.33472) < TOL)
    require([(v["i"], v["j"], v["seed"]) for v in data["D3"]] ==
            list(itertools.product((-1, 0, 1), (-1, 0, 1), (6, 16, 26))))
    for row in data["D3"]:
        require(row["work"] < 0 and row["steps"] == 24 and row["peak"] < 4)
        require(row["spent"] > design["Emax"] and row["drift"] <= design["xi"])
        require(row["error"] == max(abs(np.asarray(row["weights"])-[.375, .625])))
        require(row["error"] <= design["ceiling"])


def main():
    raw = invoke(RUN)
    require(raw == invoke(RUN))
    data = json.loads(raw)
    verify(data)
    for option, code in FAILURES.items():
        invoke(RUN, "--negative", option, blocked=code)
    for file in (RUN, HERE):
        invoke(file, isolated=True, blocked="BLOCKED_PYTHON_ENV")
    print(json.dumps(dict(**FLAGS, verdict="VETA6_CONTROLS_PASS", fixture=data["fixture"],
                          deterministic=True, direct_runs=2, f10=2, controls=FAILURES,
                          rows=[len(data["D1"]), len(data["D2"]["cycles"]), len(data["D3"])],
                          json_sha256=hashlib.sha256(raw).hexdigest()), sort_keys=True))


if __name__ == "__main__":
    main()
