"""Audit an interrupted official draw in place, without issuing new units or keys.

The original acquisition and its frozen source bundle are inputs only. Output lives
in a separate, previously absent directory. A reproduced alarm still exits with 2.
"""
import argparse
import json
from pathlib import Path
import subprocess
import sys
import numpy as np
from camino2_protocol import (ARMS,CASES,FLAGS,NAMES,PARTS,conduct,custody,estimates,
                              read,sha,write)
from empirical_bernstein import dependence_p_value
from verify_camino2 import CONTROLS


def inventory(path):
    return {p.relative_to(path).as_posix():sha(p) for p in path.rglob("*") if p.is_file()}


def audit(original,output):
    output.mkdir(parents=True,exist_ok=False)
    freeze = read(original/"pre-reserve/freeze.json")
    here = Path(__file__).parent
    for name,digest in freeze["programs"].items():
        if sha(here/name)!=digest:
            raise ValueError("frozen program changed: "+name)
    key = original/"fixture-private-key"
    outcomes = {}
    controls = {}
    for case in CASES:
        setup = original/"pre-reserve"/(case+".json")
        if sha(setup)!=freeze["records"][case]:
            raise ValueError("altered pre-reserve fit")
        frozen = read(setup)
        target = output/"replay"/case
        authored = original/"primary"/case
        try:
            result = conduct(target,key,case,frozen["fit"],frozen["plan"])
            outcomes[case] = result
        except ValueError as error:
            if not str(error).startswith("serial dependence alarm: "):
                raise
            # Validate pre-opening, acquisition and opaque scores using the frozen custody code.
            custody("blind",authored)
            signed = authored/"signed"
            assignment = read(signed/"opened_assignment.json")
            roster = read(signed/"execution_order.json")["arms"]
            ordering = np.array([[row.index(k) for k in ids]
                                 for row,ids in zip(roster,assignment["ids"],strict=True)])
            raw = np.asarray(read(signed/"opaque_scores.json")["values"])
            raw = raw.reshape(len(roster),len(ARMS),-1)
            parts,losses = estimates(raw[np.arange(len(roster))[:,None],ordering])
            outcomes[case] = dict(verdict=str(error),confirmatory_inference_admissible=False,
                serial_p={k:dependence_p_value(v) for k,v in losses.items()},
                descriptive_mean_nrmse={k:dict(zip(NAMES,map(float,m.mean(axis=0)))) for k,m in parts.items()},
                n=len(roster),**FLAGS)
        primary_files = inventory(authored)
        if not primary_files or primary_files!=inventory(target):
            raise ValueError("BLOCKED_CAMINO2_REPLAY "+case)
        write(output/(case+"-inventory.json"),dict(files=primary_files,**FLAGS))
    for name,expected in CONTROLS.items():
        if name in outcomes and outcomes[name].get("confirmatory_inference_admissible") is False:
            controls[name] = dict(expected=expected,status="UNRESOLVED_BY_REGISTERED_SERIAL_ALARM")
            continue
        run = subprocess.run([sys.executable,"-B",str(here/"verify_camino2.py"),"--output",str(original),
                              "--control",name],capture_output=True,text=True)
        controls[name] = dict(expected=expected,code=run.returncode,stdout=run.stdout.strip())
        if run.returncode!=2 or run.stdout.strip()!=expected:
            raise ValueError("BLOCKED_CAMINO2_CONTROL "+name)
    blocked = any(r.get("confirmatory_inference_admissible") is False for r in outcomes.values())
    summary = dict(verdict="BLOCKED_SERIAL_DEPENDENCE" if blocked else "PASS",
                   replay="BYTE_IDENTICAL_THROUGH_LAST_ISSUED_PHASE",controls=controls,
                   original_freeze_sha256=sha(original/"pre-reserve/freeze.json"),results=outcomes,**FLAGS)
    write(output/"audit.json",summary)
    print(json.dumps({k:v["verdict"] for k,v in outcomes.items()}),flush=True)
    return 2 if blocked else 0


if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("original",type=Path)
    p.add_argument("output",type=Path)
    args=p.parse_args()
    raise SystemExit(audit(args.original.resolve(),args.output.resolve()))
