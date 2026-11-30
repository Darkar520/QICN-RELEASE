"""Preparation and sealed scoring for the midpoint-passive SISO campaign."""
import argparse
from dataclasses import asdict
import json
import os
from pathlib import Path
import subprocess
import sys

os.environ["OPENBLAS_NUM_THREADS"] = "1"
os.environ["OMP_NUM_THREADS"] = "1"
os.environ.setdefault("XLA_FLAGS","--xla_cpu_multi_thread_eigen=false intra_op_parallelism_threads=1")

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
DOSSIER = ROOT/"rigid-identity-framework/docs/ai-platform-outputs/external-campaigns/RUTA_A_STOP_PASSIVITY_2026-11-30"
GROUPS = {"hardware":("Silverbox",),"simulator":("BoucWen",),"synthetic":("Oscillator",)}
REFERENCE = {
    "seal.json":"ef7124d3d1d9cef4885200bf7022877708dbb3b96bf9562643d90c83bb3b6185",
    "hardware-scores.json":"63c451e9077e518ef5abc8a2372c608572105e1e118e09e8d1bb9ff7aab6749e",
    "simulator-scores.json":"59868ed07594d037f77c8b3a7b1b88ac5db3e05f43c6b88c81f4cb2d082d6fbd",
    "emps-scores.json":"3932db038d447f090ac5dd3a1be11ba390bf0a1e41a7ccff1ea31e93c1355641",
}


def arguments():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output",type=Path)
    parser.add_argument("--data-dir",type=Path)
    parser.add_argument("--reference-dir",type=Path)
    parser.add_argument("--lean-receipt",type=Path)
    parser.add_argument("--phase",choices=("prepare","score","all"),default="all")
    args = parser.parse_args()
    if args.output is None:
        raise ValueError("BLOCKED_OUTPUT_REQUIRED")
    args.output = args.output.resolve()
    if args.output.is_relative_to(ROOT):
        raise ValueError("BLOCKED_OUTPUT_INSIDE_REPOSITORY")
    if args.output.exists() and not args.output.is_dir():
        raise ValueError("BLOCKED_OUTPUT_NOT_DIRECTORY")
    return args


try:
    CLI = arguments() if __name__=="__main__" else None
    import jax
    import numpy as np
    import scipy
    import closed_loop_stop_models as previous_models
    import passive_stop_models as model
    import passive_stop_synthetic as synthetic
    from closed_loop_stop_models import Blocked, FLAGS, PREFIX, SEEDS, require
    from verify_closed_loop_hysteresis import LEAK
except (ImportError,ValueError) as error:
    if __name__!="__main__":
        raise
    print("BLOCKED_PYTHON_ENV" if isinstance(error,ImportError) else str(error))
    raise SystemExit(2) from None

from verify_closed_loop_hysteresis import (DESCRIPTIVE, LABELS, REPLAY, array_sha, file_sha,
                                            load_benchmark as archive_load, metrics, normalize,
                                            opened, persist, sha, snapshot, validate_split)

PASSIVE = model.PASSIVE
CUT = PASSIVE+"_H0"
CASE_LABELS = {**LABELS, "Oscillator":synthetic.LABEL}


def boundary(case):
    return dict(evidence_label=CASE_LABELS[case],**FLAGS)


def program_hashes():
    files = ["verify_ruta_a.py","verify_ruta_a_controls.py","passive_stop_models.py",
             "passive_stop_synthetic.py","closed_loop_stop_models.py","verify_closed_loop_hysteresis.py",
             "campaign_hysteresis_data.py","campaign_hysteresis_models.py","campaign_recurrent.py",
             "requirements-camino2.txt"]
    formal = ROOT/"rigid-identity-framework/lean"
    paths = [*(HERE/name for name in files),formal/"QICNLeanV2/StopPassivity.lean",
             formal/"AuditQICNLeanV2.lean",formal/"QICNLeanV2.lean",
             ROOT/"rigid-identity-framework/scripts/v2/verify-v2.cjs"]
    return {p.relative_to(ROOT).as_posix():file_sha(p) for p in paths}


def provenance(lean):
    formal = lean.read_text(encoding="utf-8-sig",errors="replace")
    sentinels = [line for line in formal.splitlines() if line.startswith('{"lean_audited":')]
    require(len(sentinels)==1,"BLOCKED_LEAN_PASSIVITY_RECEIPT")
    attestation = json.loads(sentinels[0])
    source_name = "rigid-identity-framework/lean/QICNLeanV2/StopPassivity.lean"
    code = program_hashes()
    require(attestation["extra_axioms"]==0 and attestation.get("sorry")==0
            and attestation.get("stop_passivity_sha256")==code[source_name]
            and "Lean version 4.31.0)" in formal,"BLOCKED_LEAN_PASSIVITY_RECEIPT")
    plans = {p.relative_to(ROOT).as_posix():file_sha(p) for p in DOSSIER.glob("*.md")
             if p.name.startswith(("PRERREGISTRO","ADENDA"))}
    plans[(DOSSIER/"SHA256_PRE.json").relative_to(ROOT).as_posix()] = file_sha(DOSSIER/"SHA256_PRE.json")
    git = lambda *a:subprocess.check_output(["git","-C",str(ROOT),*a],text=True).strip()
    head = git("rev-parse","HEAD")
    require(not git("status","--porcelain","--",*code,*plans),"BLOCKED_UNCOMMITTED_PREREGISTRATION_OR_CODE")
    for name in (*code,*plans):
        git("cat-file","-e",f"{head}:{name}")
    return dict(programs=code,plans=plans,commit=head,lean_receipt_sha256=file_sha(lean),
                software=dict(jax=jax.__version__,numpy=np.__version__,scipy=scipy.__version__))


def load_benchmark(case,data):
    if case=="Oscillator":
        train,val,ids,held = synthetic.load()
        validate_split(ids)
        return train,val,ids,held,sha(snapshot(dict(poles=synthetic.POLES,radii=synthetic.RADII,
                                                    weights=synthetic.WEIGHTS,
                                                    generator=file_sha(HERE/"passive_stop_synthetic.py"))))
    return archive_load(case,data)


def history_files(reference):
    for name,digest in REFERENCE.items():
        p = reference/name
        require(p.is_file() and file_sha(p)==digest,REPLAY)
    return dict(REFERENCE)


def historical_scores(reference, group, case):
    return {r["record"]:r for r in opened(reference/(group+"-scores.json"))["results"][case]["scored_records"]}


def windows(case,u,y):
    count = 16 if case=="Silverbox" else 8
    starts = np.linspace(0,len(u)-PREFIX-512,count,dtype=int)
    U,Y = (np.stack([a[i:i+PREFIX+512] for i in starts],axis=1) for a in (u,y))
    return U,Y[:PREFIX],Y[PREFIX:]


def certify(spec, weights):
    return model.certificate(model.decode(spec,np.asarray(weights)))


def seed_record(path,inputs,spec,adjoint,train,valid,seed):
    if not path.exists():
        def progress(row):
            if row[1]%100==0:
                print(seed,row,flush=True)
        fit = model.fit(spec,train,valid,seed,progress)
        record = dict(input_sha256=inputs,spec=asdict(spec),adjoint_error=adjoint,
                      certificate=certify(spec,fit["weights"]),fit=fit,**FLAGS)
        persist(path,dict(record=record,sha256=sha(snapshot(record)),**FLAGS))
    envelope = opened(path)
    row = envelope["record"]
    require(envelope["sha256"]==sha(snapshot(row)) and row["input_sha256"]==inputs
            and row["spec"]==asdict(spec) and row["adjoint_error"]==adjoint
            and row["fit"]["seed"]==seed and len(row["fit"]["weights"])==spec.size,REPLAY)
    require(certify(spec,row["fit"]["weights"])==row["certificate"],REPLAY)
    return row


def predict(spec,weights,u,y_prefix,cut=False):
    return np.asarray(model.forward(spec,np.asarray(weights),u[:,None],y_prefix[:,None],cut=cut))


def prepare(case, data, root, spec, origin, adjoint=None):
    model.check_spec(spec)
    train,val,ids,held,digest = load_benchmark(case,data)
    validate_split(ids)
    data_scale = [float(f(x)) for x in train for f in (np.mean,np.std)]
    require(data_scale[1]>0 and data_scale[3]>0,"BLOCKED_CALIBRATION")
    tu,ty = normalize(train,data_scale)
    vu,vy = normalize(val,data_scale)
    training = windows(case,tu,ty)
    validation = vu[:,None],vy[:PREFIX,None],vy[PREFIX:,None]
    if adjoint is None:
        adjoint = model.check_gradient(spec)
    require(np.isfinite(adjoint) and 0<=adjoint<2e-9,"BLOCKED_ADJOINT")
    out = root/case
    out.mkdir(parents=True,exist_ok=True)
    meta = dict(case=case,columns=ids,archive_sha256=digest,train_sha256=array_sha(*train),
                validation_sha256=array_sha(*val),scales=data_scale,prefix=PREFIX,taps_shared=0,
                provenance=origin,**boundary(case))
    persist(out/"inputs.json",meta)
    seeds = {}
    qualified = []
    for seed in SEEDS:
        path = out/f"seed-{seed}.json"
        row = seed_record(path,file_sha(out/"inputs.json"),spec,adjoint,training,validation,seed)
        seeds[path.name] = file_sha(path)
        current = row["fit"]
        print(case,seed,"validation_mse",current["validation_mse"],flush=True)
        if current["effective_optimization_met"] and np.isfinite(current["validation_mse"]):
            qualified.append(row)
    require(qualified,"BLOCKED_INSUFFICIENT_EFFECTIVE_OPTIMIZATION")
    best = min(qualified,key=lambda row:(row["fit"]["validation_mse"],row["fit"]["seed"]))
    w = best["fit"]["weights"]
    sy,my = data_scale[3],data_scale[2]
    prediction = my+sy*predict(spec,w,vu,vy[:PREFIX])
    freeze = dict(meta,spec=asdict(spec),weights=w,selected_seed=best["fit"]["seed"],seeds=seeds,
                  certificate=best["certificate"],adjoint_error=adjoint,trainable_parameters=spec.size,
                  operations=spec.operations(),validation=metrics(val[1],prediction,sy))
    persist(out/"freeze.json",freeze)
    return freeze,held


def score(case,out,freeze,seal,held,reference=None):
    frozen = out/"freeze.json"
    require(frozen.is_file() and file_sha(frozen)==seal and frozen.read_bytes()==snapshot(freeze),REPLAY)
    for name,digest in freeze["seeds"].items():
        require((out/name).is_file() and file_sha(out/name)==digest,REPLAY)
    spec = model.check_spec(model.Spec(**freeze["spec"]))
    weights = freeze["weights"]
    require(certify(spec,weights)==freeze["certificate"],REPLAY)
    mu,su,my,sy = freeze["scales"]
    rows = []
    for i,(name,independent,(u,y)) in enumerate(held()):
        require(i+2<len(freeze["columns"]) and freeze["columns"][i+2]==name,LEAK)
        drive = (u-mu)/su
        prefix = (y[:PREFIX].copy()-my)/sy
        forecast,forces,ports,slack,saturation = map(np.asarray,model.forward(
            spec,np.asarray(weights),drive[:,None],prefix[:,None],"trace"))
        passive = my+sy*forecast
        cut = my+sy*predict(spec,weights,drive,prefix,True)
        calculated = {PASSIVE:passive,CUT:cut,"MEAN":np.full_like(passive,my)}
        scalars = {k:metrics(y,v,sy) for k,v in calculated.items()}
        rms = lambda arr:np.sqrt(np.mean(arr[PREFIX:]**2,axis=(0,1)))
        force_rms = rms(forces)
        ratios = [float(a/b) if b>0 else None for a,b in zip(rms(ports),force_rms,strict=True)]
        slack_peak = float(np.max(slack[PREFIX:]))
        require(np.isfinite(slack_peak) and slack_peak <= 1e-8*(1+float(np.max(np.abs(forces)))**2),
                model.CERTIFICATE)
        historical = reference[name] if reference else None
        matches = []
        h1 = None
        if historical:
            require(historical["test_input_sha256"]==array_sha(u,y),REPLAY)
            h1 = all(scalars[PASSIVE]["nrmse"] < historical["metrics"][k]["nrmse"]
                     for k in (previous_models.CL,previous_models.FM))
            matches = [k for k in previous_models.RIVALS
                       if historical["metrics"][k]["nrmse"]<=scalars[PASSIVE]["nrmse"]]
        verdict = "SYNTHETIC_LEARNED_ROLLOUT"
        if historical:
            verdict = "RIVAL_MATCHES_OR_EXCEEDS_QICN" if matches else "QICN_LOWER_NRMSE_DESCRIPTIVE"
        row = dict(record=name,scored_steps=len(y)-PREFIX,freeze_sha256=seal,verdict=verdict,
                   h1=h1,rivals_matching=matches,metrics=scalars,
                   historical_metrics=historical["metrics"] if historical else None,
                   test_input_sha256=array_sha(u,y),
                   prediction_sha256={k:array_sha(v[PREFIX:]) for k,v in calculated.items()},
                   authority_rms_by_block=ratios,energy_residual_max=slack_peak,
                   saturation_count_by_block=np.sum(saturation[PREFIX:],axis=(0,1,3)).tolist(),
                   independent_acquisitions=int(independent),p_bilat=1.,
                   interval=[None,None],inferential_verdict=DESCRIPTIVE,**boundary(case))
        persist(out/f"scored-{i:02}.json",row)
        rows.append(row)
    require(len(rows)==len(freeze["columns"])-2,LEAK)
    return dict(scored_records=rows,**boundary(case))


def main(root,data,reference,lean,phase="all",groups=None):
    groups = GROUPS if groups is None else groups
    require("BoucWen" not in groups.get("hardware",()) and groups==GROUPS,
            "BLOCKED_SIMULATOR_MIXED_WITH_HARDWARE")
    origin = provenance(lean)
    history = history_files(reference)
    spec = model.make_spec()
    root.mkdir(parents=True,exist_ok=True)
    lock = root/"campaign.lock"
    try:
        handle = lock.open("x")
    except FileExistsError as error:
        raise Blocked("BLOCKED_CAMPAIGN_CONCURRENT") from error
    try:
        cases = tuple(c for listed in groups.values() for c in listed)
        if phase!="score":
            grad = model.check_gradient(spec)
            contexts = {k:prepare(k,data,root,spec,origin,grad) for k in cases}
            persist(root/"seal.json",dict(provenance=origin,history=history,
                    freezes={k:file_sha(root/k/"freeze.json") for k in cases},**FLAGS))
        if phase=="prepare":
            return
        seal = opened(root/"seal.json")
        require(seal["provenance"]==origin and seal["history"]==history
                and set(seal["freezes"])==set(cases),REPLAY)
        for case in cases:
            require(file_sha(root/case/"freeze.json")==seal["freezes"][case],REPLAY)
        if phase=="score":
            contexts = {k:(opened(root/k/"freeze.json"),load_benchmark(k,data)[3]) for k in cases}
        for _ in range(2):
            for group,roster in groups.items():
                for k in roster:
                    historical = historical_scores(reference,group,k) if group!="synthetic" else None
                    freeze,held = contexts[k]
                    report = score(k,root/k,freeze,seal["freezes"][k],held,historical)
                    persist(root/f"{group}-scores.json",dict(results={k:report},**FLAGS))
            persist(root/"authority-study.json",synthetic.authority_study())
        blocked = opened(reference/"emps-scores.json")["results"]["EMPS"]["verdict"]
        persist(root/"emps-diagnostic.json",dict(historical_verdict=blocked,
                current_scope="NO_POSITION_INTEGRATOR_CERTIFIED",**boundary("EMPS")))
        print(json.dumps(dict(verdict="BYTE_IDENTICAL_SCORE_REPLAY",**FLAGS)),flush=True)
    finally:
        handle.close()
        lock.unlink()


if __name__=="__main__":
    try:
        require(all((CLI.data_dir,CLI.reference_dir,CLI.lean_receipt)),"BLOCKED_PROVENANCE_REQUIRED")
        main(CLI.output,CLI.data_dir.resolve(),CLI.reference_dir.resolve(),CLI.lean_receipt.resolve(),CLI.phase)
    except (Blocked,FileNotFoundError) as error:
        print(str(error),flush=True)
        raise SystemExit(2) from None
