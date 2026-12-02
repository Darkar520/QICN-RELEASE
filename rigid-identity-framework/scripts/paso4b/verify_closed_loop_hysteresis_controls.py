"""Isolated production-path checks. Fixtures exercise the gates without opening tests."""
import argparse
from dataclasses import asdict, replace
import os
from pathlib import Path
import subprocess
import sys
from unittest.mock import patch
import zipfile

os.environ["OPENBLAS_NUM_THREADS"] = "1"
os.environ["OMP_NUM_THREADS"] = "1"
os.environ.setdefault("XLA_FLAGS","--xla_cpu_multi_thread_eigen=false intra_op_parallelism_threads=1")

try:
    import verify_closed_loop_hysteresis as run
    import closed_loop_stop_models as models
    from closed_loop_stop_models import Blocked, CL, GR, PREFIX
    import numpy as np
except ModuleNotFoundError as error:
    if __name__ != "__main__" or (error.name or "").split(".")[0] not in {"jax", "jaxlib", "numpy", "scipy"}:
        raise
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2) from None

EXPECTED = {
    "budget_cl":"BLOCKED_HYSTERESIS_BUDGET","budget_gru":"BLOCKED_HYSTERESIS_BUDGET",
    "taps_symmetry":"BLOCKED_ASYMMETRIC_TAPS","ops":"BLOCKED_HYSTERESIS_OPS_BUDGET",
    "small_gain":"BLOCKED_SMALL_GAIN_CERTIFICATE","adjoint":"BLOCKED_ADJOINT",
    "sha256":"BLOCKED_EXTERNAL_DATA_SHA256","leak_future_y":run.LEAK,
    "label_separation":"BLOCKED_SIMULATOR_MIXED_WITH_HARDWARE","replay_tamper":run.REPLAY,
}
ORIGIN = dict(control_fixture=True,**run.FLAGS)


def rejects(expected, fn, *args):
    try:
        fn(*args)
    except Blocked as error:
        if str(error)==expected:
            return
        raise
    raise RuntimeError("production guard accepted a perturbed input: "+expected)


def fixture(specs):
    phase = np.arange(960)
    u = (.1*np.sin(phase*.11)+.05*np.sin(phase*.19))[:,None]
    y = (.15*np.sin(phase*.11-.7)+.04*np.sin(phase*.19))[:,None]
    partitions = ["train","validation","test"]
    held = lambda:iter([("test",True,(u.copy(),y.copy()))])
    # The upstream optimizer is outside the fixture's scope. Return deterministic
    # starting points while keeping the production cache, certificate and selection.
    def fitted(spec,train,valid,seed,integrated,progress):
        return dict(weights=models.initialized(spec,seed).tolist(),seed=seed,
                    effective_optimization_met=True,validation_mse=float(seed))
    return ((u,y),(u,y),partitions,held,"fixture"),fitted


def prepared(root,specs):
    loaded,fit = fixture(specs)
    gradients = {"direct":{k:models.check_gradient(v) for k,v in specs.items()}}
    with patch.object(run,"load_benchmark",return_value=loaded),patch.object(models,"fit",fit):
        freeze,held = run.prepare("Silverbox",root,root,specs,ORIGIN,gradients)
    out = root/"Silverbox"
    return out,freeze,run.file_sha(out/"freeze.json"),held,loaded,fit,gradients


def score_again(out,freeze,seal,held):
    return run.score("Silverbox",out,freeze,seal,held)


def execute(name,root,data):
    wanted = EXPECTED[name]
    specs = models.make_specs()
    if name.startswith("budget") or name in ("ops","taps_symmetry"):
        key = GR if name in ("budget_gru","taps_symmetry") else CL
        overrides = {"width":specs[key].width+1} if name.startswith("budget") else (
            {"substeps":16} if name=="ops" else {"taps":1})
        bad = replace(specs[key],**overrides)
        rejects(wanted,models.make_specs,{key:bad})
        rejects(wanted,run.prepare,"Silverbox",root,root,{**specs,key:bad},ORIGIN)
    elif name=="small_gain":
        spec = specs[CL]
        decode = models.plant_parts
        def invalid_port(spec,weights):
            parts = list(decode(spec,weights))
            if spec.family==CL:
                parts[7] = np.full(spec.width,20.)
            return parts
        w = models.initialized(spec,271)
        models.verify_small_gain(decode(spec,w),1.,np.zeros(6))
        rejects(wanted,models.verify_small_gain,invalid_port(spec,w),1.,np.zeros(6))
        out,freeze,seal,held,loaded,fit,gradients = prepared(root/"original",specs)
        with patch.object(models,"plant_parts",invalid_port):
            with patch.object(run,"load_benchmark",return_value=loaded),patch.object(models,"fit",fit):
                rejects(wanted,run.prepare,"Silverbox",root,root/"bad",specs,ORIGIN,gradients)
            rejects(wanted,score_again,out,freeze,seal,held)
    elif name=="adjoint":
        checks = {m:{key:models.check_gradient(spec,m=="integrated") for key,spec in specs.items()}
                  for m in ("direct","integrated")}
        run.persist(root/"positive-adjoints.json",dict(checks=checks,**run.FLAGS))
        def bad_gradient(*args):
            value,g = models.loss_gradient(*args)
            return value,g.at[0].add(1e-4)
        for spec in specs.values():
            rejects(wanted,models.check_gradient,spec,False,bad_gradient)
    elif name=="sha256":
        target = root/"Silverbox.zip"
        if data is None:
            with zipfile.ZipFile(target,"w") as z:
                z.writestr("perturbed.csv","V1,V2\n0,0\n")
        else:
            original = data/"Silverbox.zip"
            assert run.file_sha(original)==run.datasets.FILES["Silverbox"][1]
            raw = bytearray(original.read_bytes())
            raw[len(raw)//3] ^= 1
            target.write_bytes(raw)
        rejects(wanted,run.load_benchmark,"Silverbox",root)
        rejects(wanted,run.prepare,"Silverbox",root,root,specs,ORIGIN)
    elif name=="label_separation":
        rejects(wanted,run.main,root/"mixed",root,"all",{"hardware":("BoucWen",)})
        assert not (root/"mixed").exists()
    elif name=="leak_future_y":
        out,freeze,seal,held,*_ = prepared(root/"original",specs)
        baseline = score_again(out,freeze,seal,held)["scored_records"][0]
        altered_root = root/"altered"
        altered_root.mkdir()
        for file in out.glob("*.json"):
            if not file.name.startswith("scored-"):
                (altered_root/file.name).write_bytes(file.read_bytes())
        rid,independent,(u,y) = next(held())
        y[PREFIX:] = -y[PREFIX:]+999.
        damaged = lambda:iter([(rid,independent,(u,y))])
        changed = score_again(altered_root,freeze,seal,damaged)["scored_records"][0]
        assert changed["prediction_sha256"]==baseline["prediction_sha256"]
        ratios = {k:changed["metrics"][k]["nrmse"]/v["nrmse"] for k,v in baseline["metrics"].items()}
        assert min(ratios.values())>100
        run.persist(root/"invariance.json",dict(ratios=ratios,prediction_sha256=changed["prediction_sha256"],**run.FLAGS))
        rejects(wanted,run.validate_split,["same:0:40","same:40:80","same:39:41"])
        loaded,fit = fixture(specs)
        with patch.object(run,"load_benchmark",side_effect=lambda *_:run.validate_split(
                ["same:0:40","same:40:80","same:39:41"])):
            rejects(wanted,run.prepare,"Silverbox",root,root,specs,ORIGIN)
    else:
        out,freeze,seal,held,loaded,fit,gradients = prepared(root/"original",specs)
        score_again(out,freeze,seal,held)
        scored = out/"scored-00.json"
        genuine = scored.read_bytes()
        score_again(out,freeze,seal,held)
        assert genuine==scored.read_bytes()
        tampered = run.opened(scored)
        tampered["h1_strict"] = not tampered["h1_strict"]
        scored.write_bytes(run.snapshot(tampered))
        rejects(wanted,score_again,out,freeze,seal,held)
        scored.write_bytes(genuine)
        model = out/f"direct-{CL}-101.json"
        raw = model.read_bytes()
        replacements = dict(inputs="forged lineage",spec=asdict(replace(specs[CL],width=29)),
                            adjoint_error=1e-4,small_gain=None)
        with patch.object(run,"load_benchmark",return_value=loaded),patch.object(models,"fit",fit):
            for key,val in replacements.items():
                row = run.opened(model)
                row["data"][key] = val
                row["digest"] = run.sha(run.snapshot(row["data"]))
                model.write_bytes(run.snapshot(row))
                rejects(wanted,run.prepare,"Silverbox",root,root/"original",specs,ORIGIN,gradients)
                model.write_bytes(raw)
        frozen = out/"freeze.json"
        altered = run.opened(frozen)
        altered["modes"]["direct"]["models"][CL]["weights"][0] += .01
        frozen.write_bytes(run.snapshot(altered))
        rejects(wanted,score_again,out,altered,seal,held)
    raise Blocked(wanted)


def suite(root,data,system_python):
    root.mkdir(parents=True,exist_ok=False)
    args = ["--data-dir",str(data)] if data else []
    outcomes = {}
    for name,wanted in EXPECTED.items():
        child = root/name
        child.mkdir()
        proc = subprocess.run([sys.executable,"-B",__file__,"--output",str(child),"--control",name,*args],
                              capture_output=True,text=True)
        lines = proc.stdout.splitlines()
        if proc.returncode!=2 or not lines or lines[-1]!=wanted or proc.stderr:
            raise RuntimeError(f"{name} failed: {proc.returncode} {proc.stdout} {proc.stderr}")
        log = root/(name+".log")
        log.write_bytes(("\n".join(lines)+"\n").encode())
        outcomes[name] = dict(code=2,verdict=wanted,log_sha256=run.file_sha(log))
        print(name,wanted,flush=True)
    cli = {}
    file = root/"regular"
    file.write_bytes(b"regular file\n")
    inner = run.ROOT/"camino1c-negative-no-output"
    outside = root/"missing-dependency-output"
    assert not inner.exists() and not outside.exists()
    for verdict,python,flags,out in (
        ("BLOCKED_OUTPUT_REQUIRED",sys.executable,[],[]),
        ("BLOCKED_OUTPUT_INSIDE_REPOSITORY",sys.executable,[],["--output",str(inner)]),
        ("BLOCKED_OUTPUT_NOT_DIRECTORY",sys.executable,[],["--output",str(file)]),
        ("BLOCKED_PYTHON_ENV",system_python,["-S"],["--output",str(outside)]),
    ):
        proc = subprocess.run([python,*flags,"-B",str(run.HERE/"verify_closed_loop_hysteresis.py"),*out],
                              capture_output=True,text=True)
        assert proc.returncode==2 and proc.stdout.strip()==verdict and not proc.stderr
        cli[verdict] = dict(code=2,verdict=verdict)
    assert not inner.exists() and not outside.exists() and file.is_file()
    run.persist(root/"controls-e2e-summary.json",dict(verdict="PASS",controls=outcomes,cli=cli,**run.FLAGS))
    print("PASS",flush=True)


if __name__=="__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--output",required=True,type=Path)
    parser.add_argument("--data-dir",type=Path)
    parser.add_argument("--system-python",default=sys._base_executable)
    parser.add_argument("--control",choices=EXPECTED)
    args = parser.parse_args()
    root = args.output.resolve()
    if root.is_relative_to(run.ROOT):
        print("BLOCKED_OUTPUT_INSIDE_REPOSITORY")
        raise SystemExit(2)
    try:
        if args.control:
            execute(args.control,root,args.data_dir)
        else:
            suite(root,args.data_dir,args.system_python)
    except Blocked as error:
        print(str(error))
        raise SystemExit(2) from None
