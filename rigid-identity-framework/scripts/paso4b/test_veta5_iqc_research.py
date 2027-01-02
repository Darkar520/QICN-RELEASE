"""BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false"""
import sys

if sys.flags.no_site:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)

import hashlib
import itertools
import json
from pathlib import Path
import subprocess

try:
    import numpy as np
except ImportError:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2) from None

HERE = Path(__file__).resolve()
RUN = HERE.with_name("run_veta5_iqc_experiments.py")
FLAGS = dict(policy=__doc__, external_support_certified=False, external_holdout_used=False,
             human_review_signed=False)
FAILURES = dict(weight="BLOCKED_VETA5_IQC_CERTIFICATE", kyp="BLOCKED_VETA5_IQC_CERTIFICATE",
                params="BLOCKED_VETA5_BUDGET", ops="BLOCKED_VETA5_BUDGET",
                shortage="BLOCKED_VETA5_UNCOMPENSATED_SHORTAGE")
TOL = 1e-11


def require(ok):
    if not ok:
        raise AssertionError("Veta 5 control failed")


def invoke(path, *args, blocked=None, isolated=False):
    command = [sys.executable] + (["-S"] if isolated else []) + ["-B", str(path), *args]
    result = subprocess.run(command, capture_output=True, check=False, timeout=120)
    require(not result.stderr and result.returncode == (2 if blocked else 0))
    if blocked:
        require(result.stdout.decode().splitlines() == [blocked])
    return result.stdout


def verify(data):
    require(all(data[k] == v for k, v in FLAGS.items()))
    require(data["fixture"] == "synthetic_popov_resonator")
    require([(v["rho"], v["k"], v["factor"]) for v in data["C1"]] ==
            list(itertools.product((.95, .99), (2, 4), (1, 3))))
    require([(v["rho"], v["k"], v["factor"]) for v in data["low_drive"]] ==
            [(.99, 2, 3), (.99, 4, 3)])
    for row in data["C1"] + data["low_drive"]:
        p, k, f = row["rho"], row["k"], row["factor"]
        require(row["params"] == 4+2*k <= 128 and row["ops"] == 8*k*k+40*k+32 <= 1024)
        require(row["ordinary_work"] < 0 and row["passive_positive_H"] is False)
        require(row["sg_sup"] == (1-p)/2 and row["iqc_sup"] == "infinity")
        require(row["factor_at_16"] == 32/(1-p))
        radii = np.arange(1, k+1)/k
        credit = np.average(radii/3-radii**2/18, weights=radii)
        delta = (1-p*p)*(1-f/2)
        require(abs(row["credit"]-credit) < TOL and abs(row["delta"]-delta) < TOL)
        threshold = max(0., -delta/(row["b"]*credit))
        require(abs(row["iqc_inf"]-threshold) < TOL)
        complete = row["certified"]
        require(complete[-1]["H"] == 16 and len(row["grid"]) == 9)
        require(sorted(a["H"] for a in complete+row["exits"]) ==
                [H for H in row["grid"] if H > threshold])
        expected = [1., 2.] if (p, f, row["amplitude"]) == (.99, 3, .24) else []
        require([a["H"] for a in row["exits"]] == expected)
        for a in row["exits"]:
            require(a["steps"] == a["first_outside"] < 256)
        for a in complete+row["exits"]:
            require(0 < a["steps"] <= 256 and a["excess"] <= TOL and a["balance"] <= TOL)
            require(a["margin"] > 0 and a["d2"]*a["margin"]**2 <= a["w2"]+TOL)
            require(f == 1 or a["max_d"] <= 3+TOL)
        require(all(a["steps"] == 256 for a in complete))
    require([(v["eps"], v["seed"]) for v in data["C2"]] ==
            list(itertools.product((0., .001, .01), (11, 29, 47))))
    for a in data["C2"]:
        require(a["steps"] == 48 and a["excess"] <= TOL and a["margin"] > 0)
        require(a["max_d"] <= 3 and a["plastic"] > 0 and a["d2"]*a["margin"]**2 <= a["w2"]+TOL)
        error = max(abs(np.asarray(a["estimate"])-np.arange(1, 5)/10))
        require(a["h"] == .125 and a["bound"] == 32*a["eps"])
        require(error == a["error"] and error <= a["bound"]+TOL)
    negative = data["C3"]
    require((negative["lhs"], negative["rhs"]) == (.25, -.25))
    require((negative["x32"], negative["d31"]) == (1+2**32, 2**31))
    require(len(negative["ratios"]) == 3)
    for ratio, nu in zip(negative["ratios"], (.1, .01, .001)):
        require(0 < ratio < nu)


def main():
    raw = invoke(RUN)
    require(raw == invoke(RUN))
    data = json.loads(raw)
    verify(data)
    for option, code in FAILURES.items():
        invoke(RUN, "--negative", option, blocked=code)
    for file in (RUN, HERE):
        invoke(file, isolated=True, blocked="BLOCKED_PYTHON_ENV")
    print(json.dumps(dict(**FLAGS, verdict="VETA5_CONTROLS_PASS", fixture=data["fixture"],
                          deterministic=True, direct_runs=2, f10=2, controls=FAILURES,
                          rows=[len(data[k]) for k in ("C1", "low_drive", "C2")],
                          json_sha256=hashlib.sha256(raw).hexdigest()), sort_keys=True))


if __name__ == "__main__":
    main()
