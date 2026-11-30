"""Run Camino 1C. All output paths are supplied by the caller."""
import argparse
from dataclasses import asdict
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

os.environ["OPENBLAS_NUM_THREADS"] = "1"
os.environ["OMP_NUM_THREADS"] = "1"
os.environ.setdefault("XLA_FLAGS","--xla_cpu_multi_thread_eigen=false intra_op_parallelism_threads=1")

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
DOC = "rigid-identity-framework/docs/ai-platform-outputs/external-campaigns/CAMINO1C_CLOSED_LOOP_STOP_2026-11-30"
PHYSICAL = "retrospective_external_benchmark_uncertified"
SIMULATED = "third_party_simulator_uncertified"
GROUPS = {"hardware":("Silverbox",),"simulator":("BoucWen",),"emps":("EMPS",)}
LABELS = {"Silverbox":PHYSICAL,"BoucWen":SIMULATED,"EMPS":PHYSICAL}
WINDOWS = {"Silverbox":(512,16),"BoucWen":(512,8),"EMPS":(2048,6)}
DESCRIPTIVE = "DESCRIPTIVE_ONLY_SINGLE_ACQUISITION"
REPLAY = "BLOCKED_HYSTERESIS_REPLAY"
LEAK = "BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING"
SG = "BLOCKED_SMALL_GAIN_CERTIFICATE"
FLAGS = dict(external_support_certified=False,external_holdout_used=False)


def command_path(argv=None):
    p = argparse.ArgumentParser()
    p.add_argument("--output",type=Path)
    p.add_argument("--data-dir",type=Path)
    p.add_argument("--phase",choices=("prepare","score","all"),default="all")
    args = p.parse_args(argv)
    if args.output is None:
        raise ValueError("BLOCKED_OUTPUT_REQUIRED")
    args.output = args.output.resolve()
    if args.output.is_relative_to(ROOT):
        raise ValueError("BLOCKED_OUTPUT_INSIDE_REPOSITORY")
    if args.output.exists() and not args.output.is_dir():
        raise ValueError("BLOCKED_OUTPUT_NOT_DIRECTORY")
    return args


try:
    CLI = command_path() if __name__=="__main__" else None
    import numpy as np
    import scipy
    import jax
    import closed_loop_stop_models as models
    from closed_loop_stop_models import (CL,FF,FM,LL,H0,RIVALS,SEEDS,PREFIX,Spec,Blocked,require)
    import campaign_hysteresis_data as datasets
    from campaign_hysteresis_models import fit_siso_arx,rollout_siso_arx
except (ImportError,ValueError) as error:
    if __name__!="__main__":
        raise
    print("BLOCKED_PYTHON_ENV" if isinstance(error,ImportError) else str(error))
    raise SystemExit(2) from None


def snapshot(value):
    return (json.dumps(value,sort_keys=True,allow_nan=False,separators=(",",":"))+"\n").encode()


def sha(value):
    return hashlib.sha256(value).hexdigest()


def file_sha(file):
    with file.open("rb") as stream:
        return hashlib.file_digest(stream,"sha256").hexdigest()


def persist(path, value):
    expected = snapshot(value)
    if path.exists():
        require(path.read_bytes()==expected,REPLAY)
        return
    with tempfile.NamedTemporaryFile(dir=path.parent,delete=False) as f:
        f.write(expected)
        f.flush()
        os.fsync(f.fileno())
    # Exclusive campaign lock prevents competing writers across prepare and score.
    Path(f.name).rename(path)


def opened(path):
    return json.loads(path.read_bytes())


def array_sha(*arrays):
    parts = []
    for array in arrays:
        data = np.ascontiguousarray(array,dtype="<f8")
        parts += [snapshot(list(data.shape)),data.tobytes()]
    return sha(b"".join(parts))


def boundary(case):
    return dict(evidence_label=LABELS[case],**FLAGS)


def program_hashes():
    names = (Path(__file__).name,"closed_loop_stop_models.py","verify_closed_loop_hysteresis_controls.py",
             "campaign_hysteresis_data.py","campaign_hysteresis_models.py","campaign_recurrent.py",
             "requirements-camino2.txt")
    return {name:file_sha(HERE/name) for name in names}


def provenance():
    head = subprocess.check_output(["git","-C",str(ROOT),"rev-parse","HEAD"],text=True).strip()
    files = [f"{DOC}/PRERREGISTRO_ETAPA_0.md",f"{DOC}/SHA256_PRE.json"]
    adenda = f"{DOC}/ADENDA_PREVIA_AL_SELLADO.md"
    if (ROOT/adenda).is_file():
        files.append(adenda)
    protected = [*(HERE/name for name in program_hashes()),*(ROOT/f for f in files)]
    status = subprocess.check_output(["git","-C",str(ROOT),"status","--porcelain","--",
                                      *(p.relative_to(ROOT).as_posix() for p in protected)],text=True)
    require(not status.strip(),"BLOCKED_UNCOMMITTED_PREREGISTRATION_OR_CODE")
    for p in protected:
        subprocess.check_output(["git","-C",str(ROOT),"cat-file","-e",f"{head}:{p.relative_to(ROOT).as_posix()}"])
    plans = {f:file_sha(ROOT/f) for f in files}
    return dict(commit=head,protocol=plans,programs=program_hashes(),
                versions=dict(numpy=np.__version__,scipy=scipy.__version__,jax=jax.__version__))


def bounds(identifier):
    parts = identifier.rsplit(":",2)
    if len(parts)==1:
        return identifier,0,float("inf")
    key,lo,hi = parts
    return key,int(lo),int(hi)


def validate_split(ids):
    require(len(ids)>=3 and len(set(ids))==len(ids),LEAK)
    rows = [bounds(i) for i in ids]
    for i,(a,l,r) in enumerate(rows):
        require(0<=l<r,LEAK)
        require(not any(a==b and max(l,x)<min(r,y) for b,x,y in rows[:i]),LEAK)


def load_benchmark(case, data):
    file,digest = datasets.FILES[case]
    path = data/file
    require(path.is_file() and file_sha(path)==digest,"BLOCKED_EXTERNAL_DATA_SHA256")
    train,val,ids,held = datasets.load(case,data)
    validate_split(ids)
    return train,val,ids,held,digest


def metrics(observed,predicted,scale):
    a = observed[PREFIX:,0]
    b = predicted[PREFIX:,0]
    require(np.isfinite(b).all() and np.var(a)>0,"BLOCKED_HYSTERESIS_SCORE_DOMAIN")
    delta = b-a
    mse = float(np.mean(delta**2))
    return dict(nrmse=float(np.sqrt(mse)/scale),rmse=float(np.sqrt(mse)),vr=1-mse/float(np.var(a)),
                final_level_error=float(delta[-1]),mean_level_error=float(np.mean(delta)),
                mean_increment_error=float(np.mean(np.diff(delta))),
                increment_rmse=float(np.sqrt(np.mean(np.diff(delta)**2))))


def normalize(channels, scales):
    u,y = channels
    mu,su,my,sy = scales
    return (u-mu)/su,(y-my)/sy


def window(case,u,y):
    horizon,count = WINDOWS[case]
    length = PREFIX+horizon
    require(len(u)>=length,"BLOCKED_HYSTERESIS_WINDOW")
    starts = np.linspace(0,len(u)-length,count,dtype=int)
    return tuple(np.stack([v[t:t+length] for t in starts],axis=1) for v in (u,y))


def predict(spec, w, u, prefix, integrated, cut=False):
    return np.asarray(models.forward(spec,np.asarray(w),u[:,None],prefix[:,None],integrated,
                                     cut_port=cut))


def small_gain(spec, weights, u, prefix, integrated, cut=False):
    if not spec.is_plant:
        return None
    w = np.asarray(weights)
    parts = list(models.plant_parts(spec,w))
    if cut:
        parts[7] = np.zeros(spec.width)
    # Reject an invalid effective port before evaluating even the warm trajectory.
    models.verify_small_gain(parts,0.,np.zeros(6))
    x = np.asarray(models.forward(spec,w,u[:PREFIX,None],prefix[:,None],integrated,"state",cut))[-1,0]
    return models.verify_small_gain(parts,float(np.max(np.abs(u))),x)


def seed_record(path, inputs, spec, error, train, val, seed, integrated, reference):
    if not path.exists():
        def progress(row):
            if row[1]%100==0:
                print(spec.family,seed,row,flush=True)
        fit = models.fit(spec,train,val,seed,integrated,progress)
        cert = small_gain(spec,fit["weights"],*reference,integrated)
        content = dict(inputs=inputs,spec=asdict(spec),adjoint_error=error,small_gain=cert,fit=fit,**FLAGS)
        persist(path,dict(data=content,digest=sha(snapshot(content)),**FLAGS))
    envelope = opened(path)
    row = envelope["data"]
    require(envelope["digest"]==sha(snapshot(row)) and row["inputs"]==inputs and row["spec"]==asdict(spec)
            and row["adjoint_error"]==error and row["fit"]["seed"]==seed
            and len(row["fit"]["weights"])==spec.size,REPLAY)
    computed = small_gain(spec,row["fit"]["weights"],*reference,integrated)
    require(computed==row["small_gain"],REPLAY)
    return row


def prepare(case, data, root, specs, origin, gradients=None):
    models.verify_specs(specs)
    train,val,ids,held,archive = load_benchmark(case,data)
    tu,ty = train
    scales = [float(np.mean(tu)),float(np.std(tu)),float(np.mean(ty)),float(np.std(ty))]
    require(scales[1]>0 and scales[3]>0,"BLOCKED_HYSTERESIS_SCORE_DOMAIN")
    un,yn = normalize(train,scales)
    uv,yv = normalize(val,scales)
    base_train = window(case,un,yn)
    train_args = base_train[0],base_train[1][:PREFIX],base_train[1][PREFIX:]
    val_args = uv[:,None],yv[:PREFIX,None],yv[PREFIX:,None]
    out = root/case
    out.mkdir(parents=True,exist_ok=True)
    meta = dict(case=case,archive_sha256=archive,partitions=ids,scales=scales,
                train_sha256=array_sha(*train),validation_sha256=array_sha(*val),
                prefix=PREFIX,taps_shared=models.TAPS_SHARED,provenance=origin,
                training_windows=dict(zip(("free_steps","count"),WINDOWS[case])),**boundary(case))
    persist(out/"inputs.json",meta)
    inputs_hash = file_sha(out/"inputs.json")
    modes = ("direct","integrated") if case=="EMPS" else ("direct",)
    catalogue = {}
    for mode in modes:
        integrated = mode=="integrated"
        rows = {}
        for name,spec in specs.items():
            error = models.check_gradient(spec,integrated) if gradients is None else gradients[mode][name]
            require(np.isfinite(error) and 0<=error<2e-9,"BLOCKED_ADJOINT")
            candidates = []
            seed_hashes = {}
            for seed in SEEDS:
                path = out/f"{mode}-{name}-{seed}.json"
                row = seed_record(path,inputs_hash,spec,error,train_args,val_args,seed,integrated,(uv,yv[:PREFIX]))
                seed_hashes[path.name] = file_sha(path)
                fit = row["fit"]
                if fit["effective_optimization_met"] and np.isfinite(fit["validation_mse"]):
                    candidates.append(row)
                print(case,mode,name,seed,"val_mse",fit["validation_mse"],"effective",
                      fit["effective_optimization_met"],flush=True)
            require(bool(candidates),"BLOCKED_INSUFFICIENT_EFFECTIVE_OPTIMIZATION")
            best = min(candidates,key=lambda r:(r["fit"]["validation_mse"],r["fit"]["seed"]))
            fit = best["fit"]
            prediction = scales[2]+scales[3]*predict(spec,fit["weights"],uv,yv[:PREFIX],integrated)
            rows[name] = dict(weights=fit["weights"],seed=fit["seed"],seed_hashes=seed_hashes,
                              spec=asdict(spec),trainable_parameters=spec.size,normalization_scalars=4,
                              operations=spec.operations(integrated),adjoint_error=error,
                              small_gain=best["small_gain"],validation=metrics(val[1],prediction,scales[3]))
        cl = rows[CL]
        sp = specs[CL]
        cut = scales[2]+scales[3]*predict(sp,cl["weights"],uv,yv[:PREFIX],integrated,True)
        catalogue[mode] = dict(models=rows,paired_H0_validation=metrics(val[1],cut,scales[3]))
    arx = fit_siso_arx(un,yn,uv,yv)
    primary_mode = modes[-1]
    admitted = case!="EMPS" or all(v["validation"]["vr"]>.5 for v in catalogue[primary_mode]["models"].values())
    freeze = dict(meta,modes=catalogue,arx=arx,primary_mode=primary_mode,admitted=admitted,
                  admission_verdict="ADMITTED" if admitted else "BLOCKED_EMPS_IN_DISTRIBUTION")
    persist(out/"freeze.json",freeze)
    return freeze,held


def score(case, out, freeze, seal, records):
    file = out/"freeze.json"
    require(file.is_file() and file_sha(file)==seal and file.read_bytes()==snapshot(freeze),REPLAY)
    for mode in freeze["modes"].values():
        for row in mode["models"].values():
            for path,digest in row["seed_hashes"].items():
                require((out/path).is_file() and file_sha(out/path)==digest,REPLAY)
    if not freeze["admitted"]:
        return dict(verdict=freeze["admission_verdict"],scored_records=[],**boundary(case))
    fit = freeze["modes"][freeze["primary_mode"]]["models"]
    specs = {k:Spec(**row["spec"]) for k,row in fit.items()}
    models.verify_specs(specs)
    integrated = freeze["primary_mode"]=="integrated"
    mu,su,my,sy = freeze["scales"]
    result = []
    for i,(name,independent,channels) in enumerate(records()):
        require(freeze["partitions"][i+2]==name,LEAK)
        u,y = channels
        input_norm = (u-mu)/su
        prefix = (y[:PREFIX].copy()-my)/sy
        calculated = {}
        certificates = {}
        for key,row in {**fit,H0:fit[CL]}.items():
            spec = specs[CL if key==H0 else key]
            cert = small_gain(spec,row["weights"],input_norm,prefix,integrated,key==H0)
            pr = my+sy*predict(spec,row["weights"],input_norm,prefix,integrated,key==H0)
            calculated[key] = pr
            if cert is not None:
                certificates[key] = cert
        arx = freeze["arx"]
        calculated["ARX"] = my+sy*rollout_siso_arx(arx["weights"],input_norm,prefix,arx["na"],arx["nb"])
        calculated["MEAN"] = np.full(y.shape,my)
        metrics_table = {k:metrics(y,v,sy) for k,v in calculated.items()}
        q = metrics_table[CL]["nrmse"]
        deltas = {k:v["nrmse"]-q for k,v in metrics_table.items() if k!=CL}
        matches = [k for k in RIVALS if deltas[k]<=0]
        rec = dict(record=name,scored_steps=len(u)-PREFIX,freeze_sha256=seal,
                   independent_acquisitions=int(independent),inferential_verdict=DESCRIPTIVE,
                   p_bilat=1.,interval=[None,None],metrics=metrics_table,
                   verdict="RIVAL_MATCHES_OR_EXCEEDS_QICN" if matches else "QICN_LOWER_NRMSE_DESCRIPTIVE",
                   h1_strict=all(deltas[k]>0 for k in (FF,LL)),h1_vs_budget_matched_ff=deltas[FM]>0,
                   paired_H0_improves=deltas[H0]>0,deltas_vs_cl=deltas,rivals_matching=matches,
                   prediction_sha256={k:array_sha(p[PREFIX:]) for k,p in calculated.items()},
                   test_input_sha256=array_sha(u,y),small_gain=certificates,**boundary(case))
        persist(out/f"scored-{i:02}.json",rec)
        result.append(rec)
    require(len(result)==len(freeze["partitions"])-2,LEAK)
    return dict(scored_records=result,**boundary(case))


def main(root, data, phase="all", groups=None):
    groups = GROUPS if groups is None else groups
    require("BoucWen" not in groups.get("hardware",()) and groups==GROUPS,
            "BLOCKED_SIMULATOR_MIXED_WITH_HARDWARE")
    origin = provenance()
    specs = models.make_specs()
    root.mkdir(parents=True,exist_ok=True)
    lock = root/"campaign.lock"
    try:
        handle = lock.open("x")
    except FileExistsError as error:
        raise Blocked("BLOCKED_CAMPAIGN_CONCURRENT") from error
    try:
        cases = tuple(c for rows in groups.values() for c in rows)
        if phase!="score":
            gradients = {m:{k:models.check_gradient(s,m=="integrated") for k,s in specs.items()}
                         for m in ("direct","integrated")}
            contexts = {k:prepare(k,data,root,specs,origin,gradients) for k in cases}
            seals = {k:file_sha(root/k/"freeze.json") for k in contexts}
            persist(root/"seal.json",dict(freezes=seals,provenance=origin,**FLAGS))
        if phase=="prepare":
            return
        seal = opened(root/"seal.json")
        require(seal["provenance"]==origin and set(seal["freezes"])==set(cases),REPLAY)
        for k in cases:
            require(file_sha(root/k/"freeze.json")==seal["freezes"][k],REPLAY)
        if phase=="score":
            contexts = {k:(opened(root/k/"freeze.json"),load_benchmark(k,data)[3]) for k in cases}
        for _ in range(2):
            for name, roster in groups.items():
                results = {k:score(k,root/k,contexts[k][0],seal["freezes"][k],contexts[k][1]) for k in roster}
                persist(root/f"{name}-scores.json",dict(results=results,**FLAGS))
        print(json.dumps(dict(verdict="BYTE_IDENTICAL_SCORE_REPLAY",**FLAGS)),flush=True)
    finally:
        handle.close()
        lock.unlink()


if __name__=="__main__":
    try:
        require(CLI.data_dir is not None,"BLOCKED_DATA_DIR_REQUIRED")
        main(CLI.output,CLI.data_dir.resolve(),CLI.phase)
    except (Blocked,FileNotFoundError) as error:
        print(str(error),flush=True)
        raise SystemExit(2) from None
