"""Run from an environment with NumPy, SciPy and CPU JAX (64-bit arithmetic)."""

import argparse
import subprocess
import sys
from pathlib import Path

from camino2_protocol import (CASES,C,G,GP,H,L,NO_ADVANTAGE,FLAGS,LEAK,ALPHA_ERROR,
                              audit_geometry,certificate,conduct,custody,guard,guard_alpha,
                              planning,read,sha,write,require,Blocked,secrets)

CONTROLS={"budget":"BLOCKED_MEMORY_RIVAL_BUDGET","horizon":LEAK,"weak":"BLOCKED_WEAK_MEMORY_RIVAL",
          "alpha":ALPHA_ERROR,"C1":NO_ADVANTAGE,"C2":NO_ADVANTAGE}


def negative(root,name):
    if name in CASES:
        reg=root/"primary"/name
        custody("review",reg)
        result=read(reg/"result.json")
        require(sha(reg/"result.json")==read(reg/"signed/review_decision.json")["result_sha256"]
                and result["verdict"]==NO_ADVANTAGE and (name!="C1" or
                any(k in (C,L) for k in result["matching"])), "BLOCKED_CAMINO2_CONTROL",name)
        raise Blocked(result["verdict"],result["ranking"])
    setup=read(root/"pre-reserve"/"S.json")
    model=setup["fit"]["models"][G]
    if name=="budget": model["weights"].append(0)
    if name=="horizon": model["weights_by_speed"]={"slow":model["weights"]}
    if name=="weak": model["quality"]["nrmse"]=max(x["nrmse"] for x in setup["fit"]["baselines"].values())
    if name=="alpha":
        setup["plan"]["alpha"]["S:D2"]="1/479"
        guard_alpha(setup["plan"]["alpha"])
    guard(setup["fit"])
    raise RuntimeError("negative control accepted")


def run(root,prepared):
    from camino2_fit import fit,refine,calibration,metrics,baselines
    from camino2_models import simulate,truth
    import numpy as np
    require(not root.is_relative_to(Path(__file__).resolve().parents[3]),"BLOCKED_OUTPUT_INSIDE_REPOSITORY")
    root.mkdir(parents=True,exist_ok=False)
    setup=root/"pre-reserve"
    setup.mkdir()
    write(setup/"geometry.json",audit_geometry())
    write(setup/"plant.json",certificate())
    plans={}
    for case in CASES:
        if prepared is None:
            first=setup/("initial-"+case+".json")
            dest=setup/("refined-"+case+".json")
            fit(case,first)
            refine(case,first,dest)
        else:
            dest=prepared/("refined-A-"+case+".json")
        fitted=read(dest)
        require(fitted["regime"]==case,"BLOCKED_CAMINO2_FIT_SOURCE")
        guard(fitted)
        validation=calibration(case,"validation")[0]
        targets=validation.target[validation.window]
        for row in [*fitted["models"].values(),fitted["previous_sensor_diagnostic"]]:
            raw=simulate(row["law"],np.asarray(row["weights"]),validation)[0]
            require(metrics(targets,raw)==row["quality"],"BLOCKED_CAMINO2_FIT_SOURCE")
        bases=baselines(calibration(case,"training"),[validation])
        require(fitted["baselines"]=={k:metrics(targets,v[validation.window]) for k,v in bases.items()},
                "BLOCKED_CAMINO2_FIT_SOURCE")
        plan=planning(case,fitted)
        plans[case]=(fitted,plan)
        write(setup/(case+".json"),{"fit":fitted,"plan":plan,"source_sha256":sha(dest),**FLAGS})
    programs={p.name:sha(p) for p in Path(__file__).parent.glob("*camino2*") if p.is_file()}
    write(setup/"freeze.json",{"records":{c:sha(setup/(c+".json")) for c in CASES},"programs":programs,**FLAGS})
    key=root/"fixture-private-key"
    key.write_bytes(secrets.token_bytes(32))
    results={}
    for name in ("primary","replay"):
        for case in CASES:
            results[case]=conduct(root/name/case,key,case,*plans[case])
    def inventory(folder):
        return {p.relative_to(folder).as_posix():sha(p) for p in folder.rglob("*") if p.is_file()}
    files=inventory(root/"primary")
    require(files==inventory(root/"replay"),"BLOCKED_CAMINO2_REPLAY")
    write(root/"replay.json",{"files":files,**FLAGS})
    checks=[]
    for name,expected in CONTROLS.items():
        p=subprocess.run([sys.executable,"-B",__file__,"--output",str(root),"--control",name],
                         capture_output=True,text=True)
        require(p.returncode==2 and expected==p.stdout.strip(),"BLOCKED_CAMINO2_CONTROL",[name,p.stdout,p.stderr])
        checks.append({"control":name,"code":p.returncode,"verdict":expected})
    write(root/"summary.json",{"verdict":"PASS","controls":checks,"replayed_files":len(files),
         "results":results,**FLAGS})


if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--prepared-fits",type=Path)
    parser.add_argument("--control",choices=list(CONTROLS))
    args=parser.parse_args()
    try:
        if args.control:
            negative(args.output,args.control)
        else:
            run(args.output.resolve(),args.prepared_fits)
            print("PASS")
    except Blocked as error:
        print(error.reason)
        if not args.control: print(error.detail,file=sys.stderr)
        raise SystemExit(2)
