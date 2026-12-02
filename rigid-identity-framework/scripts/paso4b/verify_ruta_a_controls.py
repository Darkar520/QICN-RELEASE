"""Subprocess-isolated negative controls through Ruta A production paths."""
import argparse
from dataclasses import replace
import os
from pathlib import Path
import subprocess
import sys
from unittest.mock import patch

try:
    import verify_ruta_a as campaign
    import passive_stop_models as model
    import closed_loop_stop_models as legacy
    import numpy as np
    from closed_loop_stop_models import Blocked, FLAGS, PREFIX
except ModuleNotFoundError as error:
    if __name__ != "__main__" or (error.name or "").split(".")[0] not in {"jax", "jaxlib", "numpy", "scipy"}:
        raise
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2) from None

EXPECTED = {
    "passivity_sign":model.CERTIFICATE,"kyp_or_energy":model.CERTIFICATE,
    "budget":"BLOCKED_HYSTERESIS_BUDGET","taps_symmetry":"BLOCKED_ASYMMETRIC_TAPS",
    "ops":"BLOCKED_HYSTERESIS_OPS_BUDGET","adjoint":"BLOCKED_ADJOINT",
    "sha256":"BLOCKED_EXTERNAL_DATA_SHA256","leak_future_y":campaign.LEAK,
    "label_separation":"BLOCKED_SIMULATOR_MIXED_WITH_HARDWARE","replay_tamper":campaign.REPLAY,
}
ORIGIN = dict(control_fixture=True,**FLAGS)


def rejection(expected, function, *args):
    try:
        function(*args)
    except Blocked as error:
        if str(error)==expected:
            return
        raise
    raise RuntimeError("production allowed negative fixture: "+expected)


def fixture():
    t = np.arange(960)
    u = (.1*np.sin(.11*t)+.05*np.sin(.19*t))[:,None]
    y = (.15*np.sin(.11*t-.7)+.04*np.sin(.19*t))[:,None]
    held = lambda:iter([("test",True,(u.copy(),y.copy()))])
    def weights(spec,train,validation,seed,progress):
        # Testing custody and validation of cached weights. Training is upstream of
        # these controls and gets its own official receipts and gradient check.
        return dict(weights=model.initialize(spec,seed).tolist(),seed=seed,
                    effective_optimization_met=True,validation_mse=float(seed),**FLAGS)
    return ((u,y),(u,y),["train","val","test"],held,"fixture"),weights


def prepared(path,spec):
    data,fit = fixture()
    adjoint = model.check_gradient(spec)
    with patch.object(campaign,"load_benchmark",return_value=data),patch.object(model,"fit",fit):
        record,held = campaign.prepare("Silverbox",path,path,spec,ORIGIN,adjoint)
    out = path/"Silverbox"
    return out,record,campaign.file_sha(out/"freeze.json"),held,adjoint


def score(out,record,seal,held):
    return campaign.score("Silverbox",out,record,seal,held)


def execute(name,root,data):
    expected = EXPECTED[name]
    spec = model.make_spec()
    if name in ("budget","ops","taps_symmetry"):
        changes = {"blocks":5} if name=="budget" else {"substeps":2} if name=="ops" else {"taps":1}
        try:
            model.make_spec(**changes)
        except Blocked as error:
            assert str(error)==expected
        else:
            raise AssertionError("factory accepted invalid spec")
        rejection(expected,campaign.prepare,"Silverbox",root,root,replace(spec,**changes),ORIGIN)
    elif name in ("passivity_sign","kyp_or_energy"):
        a,w = fixture()
        out,frozen,seal,held,adjoint = prepared(root/"original",spec)
        decode = model.decode
        for variant in ("negative_weight","positive_feedback") if name=="passivity_sign" else ("negative_damping",):
            def altered(spec,parameters):
                parts = list(decode(spec,parameters))
                if variant=="negative_weight":
                    parts[5] = np.asarray(parts[5]).copy()
                    parts[5][0,0] = -.25
                elif variant=="positive_feedback":
                    parts[6] = 1
                else:
                    parts[1] = -np.asarray(parts[1])
                return parts
            rejection(expected,model.certificate,altered(spec,model.initialize(spec,271)))
            with patch.object(model,"decode",altered):
                with patch.object(campaign,"load_benchmark",return_value=a),patch.object(model,"fit",w):
                    rejection(expected,campaign.prepare,"Silverbox",root,root/variant,spec,ORIGIN,adjoint)
                rejection(expected,score,out,frozen,seal,held)
        if name=="kyp_or_energy":
            effective = decode(spec,model.initialize(spec,271))
            with patch.object(model,"_solve",return_value=[1,0,1]):
                rejection(expected,model.certificate,effective)
    elif name=="adjoint":
        inherited = legacy.make_specs()
        errors = {k:legacy.check_gradient(s) for k,s in inherited.items()}
        errors[model.PASSIVE] = model.check_gradient(spec)
        campaign.persist(root/"positive-adjoints.json",dict(errors=errors,**FLAGS))
        def perturb(g):
            def wrapped(*args):
                value,array = g(*args)
                return value,array.at[0].add(1e-4)
            return wrapped
        rejection(expected,model.check_gradient,spec,perturb(model.loss_gradient))
        for s in inherited.values():
            rejection(expected,legacy.check_gradient,s,False,perturb(legacy.loss_gradient))
    elif name=="sha256":
        from campaign_hysteresis_data import FILES
        original = data/"Silverbox.zip"
        assert campaign.file_sha(original)==FILES["Silverbox"][1]
        contents = bytearray(original.read_bytes())
        contents[len(contents)//3] ^= 1
        (root/"Silverbox.zip").write_bytes(contents)
        rejection(expected,campaign.load_benchmark,"Silverbox",root)
        rejection(expected,campaign.prepare,"Silverbox",root,root,spec,ORIGIN)
    elif name=="label_separation":
        rejection(expected,campaign.main,root/"mixed",root,root,root/"lean.log","all",{"hardware":("BoucWen",)})
        assert not (root/"mixed").exists()
    elif name=="leak_future_y":
        out,frozen,seal,held,_ = prepared(root/"original",spec)
        baseline = score(out,frozen,seal,held)["scored_records"][0]
        new = root/"altered"
        new.mkdir()
        for file in out.glob("*.json"):
            if not file.name.startswith("scored-"):
                (new/file.name).write_bytes(file.read_bytes())
        rid,independent,(u,y) = next(held())
        y[PREFIX:] = -y[PREFIX:]+999.
        altered = score(new,frozen,seal,lambda:iter([(rid,independent,(u,y))]))["scored_records"][0]
        assert altered["prediction_sha256"]==baseline["prediction_sha256"]
        ratios = {k:altered["metrics"][k]["nrmse"]/v["nrmse"] for k,v in baseline["metrics"].items()}
        assert min(ratios.values())>100
        campaign.persist(root/"leak-invariance.json",dict(ratios=ratios,**FLAGS))
        bad,w = fixture()
        bad = bad[:2]+(["same:0:40","same:40:80","same:39:41"],)+bad[3:]
        with patch.object(campaign,"load_benchmark",return_value=bad):
            rejection(expected,campaign.prepare,"Silverbox",root,root,spec,ORIGIN)
    else:
        out,frozen,seal,held,adjoint = prepared(root/"original",spec)
        data,fit = fixture()
        score(out,frozen,seal,held)
        saved = out/"scored-00.json"
        genuine = saved.read_bytes()
        score(out,frozen,seal,held)
        assert genuine==saved.read_bytes()
        changed = campaign.opened(saved)
        changed["scored_steps"] += 1
        saved.write_bytes(campaign.snapshot(changed))
        rejection(expected,score,out,frozen,seal,held)
        saved.write_bytes(genuine)
        seed = out/"seed-101.json"
        seed_bytes = seed.read_bytes()
        with patch.object(campaign,"load_benchmark",return_value=data),patch.object(model,"fit",fit):
            for key,value in (("fit",dict(campaign.opened(seed)["record"]["fit"],seed=999)),
                              ("certificate",None),("adjoint_error",1e-4)):
                row = campaign.opened(seed)
                row["record"][key] = value
                row["sha256"] = campaign.sha(campaign.snapshot(row["record"]))
                seed.write_bytes(campaign.snapshot(row))
                rejection(expected,campaign.prepare,"Silverbox",root,root/"original",spec,ORIGIN,adjoint)
                seed.write_bytes(seed_bytes)
        path = out/"freeze.json"
        mutated = campaign.opened(path)
        mutated["weights"][0] += .01
        path.write_bytes(campaign.snapshot(mutated))
        rejection(expected,score,out,mutated,seal,held)
    raise Blocked(expected)


def main(root,data,base_python,profile="full"):
    root.mkdir(parents=True,exist_ok=False)
    results = {}
    skipped = ["sha256"] if profile == "public" else []
    for name,expected in EXPECTED.items():
        if name in skipped:
            continue
        child = root/name
        child.mkdir()
        command = [sys.executable,"-B",__file__,"--output",str(child),"--profile",profile,"--control",name]
        if data is not None:
            command.extend(["--data-dir",str(data)])
        proc = subprocess.run(command,capture_output=True,text=True)
        lines = proc.stdout.splitlines()
        assert proc.returncode==2 and lines and lines[-1]==expected and not proc.stderr,(
            name,proc.returncode,proc.stdout,proc.stderr)
        log = root/(name+".log")
        log.write_bytes(("\n".join(lines)+"\n").encode())
        results[name] = dict(code=2,verdict=expected,log_sha256=campaign.file_sha(log))
        print(name,expected,flush=True)
    regular = root/"regular"
    regular.write_text("fixture",encoding="utf-8")
    inside = campaign.ROOT/"ruta-a-control-must-not-create"
    outside = root/"missing-python"
    assert not inside.exists() and not outside.exists()
    entry = str(campaign.HERE/"verify_ruta_a.py")
    cli = {}
    for verdict,command in (
        ("BLOCKED_OUTPUT_REQUIRED",[sys.executable,"-B",entry]),
        ("BLOCKED_OUTPUT_INSIDE_REPOSITORY",[sys.executable,"-B",entry,"--output",str(inside)]),
        ("BLOCKED_OUTPUT_NOT_DIRECTORY",[sys.executable,"-B",entry,"--output",str(regular)]),
        ("BLOCKED_PYTHON_ENV",[base_python,"-S","-B",entry,"--output",str(outside)]),
    ):
        proc = subprocess.run(command,capture_output=True,text=True)
        assert proc.returncode==2 and proc.stdout.strip()==verdict and not proc.stderr,proc
        cli[verdict] = dict(code=2,verdict=verdict)
    assert not inside.exists() and not outside.exists()
    campaign.persist(root/"controls-e2e-summary.json",dict(verdict="PASS",profile=profile,
        skipped_due_to_external_data=skipped,controls=results,cli=cli,human_review_signed=False,**FLAGS))
    print("PASS",flush=True)


if __name__=="__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--data-dir",type=Path,default=os.environ.get("QICN_RUTA_A_DATA_DIR"))
    parser.add_argument("--python-without-deps",default=sys._base_executable)
    parser.add_argument("--profile",choices=("full","public"),default="full")
    parser.add_argument("--control",choices=EXPECTED)
    args = parser.parse_args()
    try:
        root = args.output.resolve()
        if args.profile == "full":
            legacy.require(args.data_dir is not None,"BLOCKED_EXTERNAL_DATA_SHA256")
            data = args.data_dir.resolve()
        else:
            legacy.require(args.control != "sha256","BLOCKED_EXTERNAL_DATA_SHA256")
            data = None
        legacy.require(not root.is_relative_to(campaign.ROOT),"BLOCKED_OUTPUT_INSIDE_REPOSITORY")
        if args.control:
            execute(args.control,root,data)
        else:
            main(root,data,args.python_without_deps,args.profile)
    except Blocked as error:
        print(str(error),flush=True)
        raise SystemExit(2) from None
