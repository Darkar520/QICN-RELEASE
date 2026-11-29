"""Prospective power, fixed-budget model guard, opaque scoring and signed replay."""

from dataclasses import asdict
from fractions import Fraction
import hashlib
import hmac
import json
from pathlib import Path
import secrets
import subprocess
import sys

import numpy as np

from camino2_design import ARMS,CAUSAL,D2,R2,FLAGS,NOISE,waveform,source,certificate,audit_geometry
from camino2_models import Batch,C,G,GP,H,L,Q,FAMILIES,metadata,simulate,truth
from opcion1_protocol import (NO_ADVANTAGE,MATCHES,HOMOTOPY,ALPHA,canonical_decimal,GRID,MARGIN,
                              EFFECTS,EQUIV,REFERENCE,LEAK,ALPHA_ERROR)
from empirical_bernstein import confirmatory_family,interval,power
from trained_closed_loop_rivals import Blocked,require

PARTS=("D2","R2","D2_plus_R2")
CONTRASTS=tuple(row[0] for row in (*EFFECTS,*EQUIV))+PARTS
CASES=("S","C1","C2")
NAMES=(*FAMILIES,"GRU_previous_sensor_diagnostic")
HERE=Path(__file__).resolve().parent


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream,"sha256").hexdigest()


def write(path,obj):
    with path.open("x",encoding="utf8",newline="\n") as stream:
        json.dump(obj,stream,sort_keys=True,allow_nan=False,default=str,separators=(",",":"))
        stream.write("\n")


def read(path):
    return json.loads(path.read_bytes())


def guard(fit):
    require(fit["verdict"]=="FIT_READY" and set(fit["models"])==set(FAMILIES),
            "BLOCKED_WEAK_MEMORY_RIVAL")
    require(max(fit["adjoint_errors"].values())<2e-9 and GP in fit["adjoint_errors"],"BLOCKED_CAMINO2_ADJOINT")
    rows=[*[(name,fit["models"][name]) for name in FAMILIES],(GP,fit["previous_sensor_diagnostic"])]
    for name,a in rows:
        require(len(a["weights"])==9,"BLOCKED_MEMORY_RIVAL_BUDGET")
        require("weights_by_speed" not in a and "weights_by_horizon" not in a and
                (a["law"]==name or (name==G and a["law"]==GP)),LEAK)
        if name!=Q:
            q=a["quality"]
            require(a["converged"] and a["movement"]>1e-8 and q["vr"]>=.1 and q["variance_ratio"]>=.1
                    and all(q["nrmse"]<v["nrmse"] for v in fit["baselines"].values()),"BLOCKED_WEAK_MEMORY_RIVAL")
    return [(a["law"],np.array(a["weights"])) for _,a in rows]


def allocation():
    return {r+":"+c:str(ALPHA) for r in CASES for c in CONTRASTS}


def guard_alpha(plan):
    require(plan.keys()==allocation().keys() and all(Fraction(v)==ALPHA for v in plan.values())
            and sum(map(Fraction,plan.values()))==Fraction(1,20),ALPHA_ERROR)


def bank(case,stream,n,fit=None,noise_stream=None,excursions=None):
    """Generate either forecasts or acquisition. Layout is unit, arm, channel, sample."""
    rng=source(case,stream,"waveform")
    signs=rng.choice([-1,1],n)
    scales=rng.uniform(.98,1,n)
    models=guard(fit) if fit is not None else [truth(case)]
    records=[]
    for arm in ARMS:
        u,win,events=waveform(arm,1,1.)
        batch=Batch(u[:,None,:]*(signs*scales)[None,:,None],events,win)
        values=[]
        for law,w in models:
            samples=simulate(law,w,batch)[0].T
            if fit is None:
                noise=source(case,stream,noise_stream or "sensor",arm)
                samples+=noise.uniform(-NOISE,NOISE,samples.shape)
            else:
                require(np.isfinite(samples).all(),"BLOCKED_FROZEN_PREDICTION")
                if excursions is not None:
                    excursions.append({"arm":arm,"law":law,"min":float(samples.min()),"max":float(samples.max()),
                                       "count_outside":int(np.sum((samples<0)|(samples>1)))})
                samples=np.clip(samples,0.,1.)
            require(np.isfinite(samples).all() and samples.min()>=0 and samples.max()<=1,
                    "BLOCKED_OUT_OF_FROZEN_SUPPORT",{"case":case,"arm":arm,"model":law,
                    "min":float(samples.min()),"max":float(samples.max())})
            values.append(np.repeat(samples,84//len(win),axis=1))
        records.append(np.stack(values,axis=1))
    data=np.stack(records,axis=1)
    if fit is not None:
        ref=np.stack([data[:,ARMS.index(REFERENCE.get(a,a)),0,:] for a in ARMS],axis=1)
        return np.concatenate((ref[:,:,None,:],data),axis=2)
    return data


def estimates(scores):
    losses={}
    for name,left,right in (*EFFECTS,*EQUIV):
        losses[name]=scores[:,ARMS.index(left),0]-scores[:,ARMS.index(right),0]
    d=scores[:,[ARMS.index(a) for a in D2],1:].mean(axis=1)
    r=scores[:,[ARMS.index(a) for a in R2],1:].mean(axis=1)
    parts=dict(zip(PARTS,(d,r,(d+r)/2)))
    for name,m in parts.items():
        losses[name]=m[:,1:4].min(axis=1)-m[:,0]
    return parts,losses


def planning(case,fit):
    left,right=(bank(case,"instrument",8,noise_stream=s) for s in ("one","two"))
    eps=max(NOISE,float(np.sqrt(np.mean((left-right)**2,axis=-1)).max()))+.00001
    excursions=[]
    pred=bank(case,"pilot-observation-projection-v2",24,fit,excursions=excursions)
    obs=bank(case,"pilot-observation-projection-v2",24)
    scores=np.sqrt(np.mean((pred-obs)**2,axis=-1))
    _,diff=estimates(scores)
    profile={}
    for name in PARTS:
        delta=diff[name]
        center=float(delta.mean())
        margin=(center-MARGIN if case=="S" else MARGIN-center)-2*eps
        curve={str(n):power(n,2,float(np.max(np.abs(delta-center))),margin,float(ALPHA))[0] for n in GRID}
        profile[name]={"mean":center,"power":curve}
    sizes=[n for n in GRID if profile[PARTS[-1]]["power"][str(n)]>=.8]
    return {"n":sizes[0] if sizes else max(GRID),"power_target":bool(sizes),"epsilon":eps,
            "pilot":profile,"alpha":allocation(),"raw_readout_extrema":excursions,"pilot_mean_baseline_nrmse":float(
                np.sqrt(((obs-obs.mean())**2).mean(axis=-1)).mean()),**FLAGS}


def adjudicate(case,scores,fit,plan,ids,receipt):
    guard_alpha(plan["alpha"])
    parts,losses=estimates(scores)
    n=plan["n"]
    require(len(ids)==len(set(ids))==len(scores)==n,"BLOCKED_FROZEN_SAMPLE_SIZE_OR_ORDER")
    rows=[dict(id=k,range=[-1,1],alpha=canonical_decimal(ALPHA),deltas=v.tolist()) for k,v in losses.items()]
    report=confirmatory_family(rows,family_alpha=canonical_decimal(Fraction(1,60)),epsilon=plan["epsilon"],
                                block_ids=ids,independence_record=receipt)
    intervals={k:{**asdict(bounds),"serial_p":p} for k,(bounds,p) in report.items()}
    individual={key:{name:asdict(interval((m[:,i]-m[:,0]).tolist(),(-1,1),float(ALPHA),plan["epsilon"]))
                     for i,name in enumerate(NAMES) if i} for key,m in parts.items()}
    w=np.array(fit["models"][H]["weights"])
    alpha,beta,_=metadata(H,w)
    hom=float(min(alpha))>=.998 and abs(beta)<=.01
    passed={k:intervals[k]["lower_bernstein"]>.015 for k,*_ in EFFECTS}
    passed.update({k:intervals[k]["lower_bernstein"]>-.049 and intervals[k]["upper_bernstein"]<.049
                   for k,*_ in EQUIV})
    best=all(intervals[k]["lower_bernstein"]>MARGIN for k in PARTS)
    check=all(d[H]["lower_bernstein"]>MARGIN for d in individual.values()) or hom
    gp=all(d[NAMES[-1]]["lower_bernstein"]>MARGIN for d in individual.values())
    means={k:dict(zip(NAMES,map(float,m.mean(axis=0)))) for k,m in parts.items()}
    matched=[k for k in NAMES[1:] if means[PARTS[-1]][k]<=means[PARTS[-1]][Q]]
    return {"regime":case,"n":n,"verdict":"INTERNAL_DRY_RUN_DISTINCTIVE_VS_NON_HOMOTOPIC_RIVALS"
            if best and check and gp and all(passed.values()) else NO_ADVANTAGE,
            "ranking":MATCHES if matched else "QICN_LOWER_MEAN_NRMSE","matching":matched,
            "previous_sensor_separated":gp,"homotopy":HOMOTOPY if hom else "HOMOTOPY_CRITERION_NOT_MET",
            "mean_nrmse":means,"intervals":intervals,"individual":individual,"causal":passed,**FLAGS}


def custody(action,root,*args):
    subprocess.run(["node",str(HERE/"camino2_custody.cjs"),action,str(root),*map(str,args)],check=True)


def score_blind(view,signals,forecast):
    # This function accepts only the committed scorer view and the two numeric payloads.
    for path,name in ((signals,"bench_physical_telemetry"),(forecast,"opaque_forecasts")):
        require(sha(path)==read(view/(name+".json"))["payload_sha256"],"BLOCKED_BLINDING_QUARANTINE")
    observed=np.load(signals,allow_pickle=False)
    predictions=np.load(forecast,allow_pickle=False)
    require(predictions.shape==(len(observed),len(NAMES)+1,84) and observed.shape[1:]==(1,84),
            "BLOCKED_BLINDING_QUARANTINE")
    return np.sqrt(np.mean((predictions-observed)**2,axis=-1))


def conduct(root,keyfile,case,fit,plan):
    signed=root/"signed"
    signed.mkdir(parents=True)
    secret=keyfile.read_bytes()
    def token(*v):
        return hmac.digest(secret,json.dumps([case,*v]).encode(),"sha256").hex()[:32]
    n=plan["n"]
    block_ids=[token("block",b) for b in range(n)]
    ids=[[token("arm",b,a) for a in ARMS] for b in range(n)]
    orders=np.array([sorted(range(len(ARMS)),key=lambda i:token("order",row[i])) for row in ids])
    rows=np.arange(n)[:,None]
    assignment={"ids":ids,"arms":ARMS,"salt":token("labels"),**FLAGS}
    commitment=hashlib.sha256(json.dumps(assignment,sort_keys=True).encode()).hexdigest()
    def payload(name,num):
        path=root/(name+".npy")
        np.save(path,num[rows,orders].reshape((-1,*num.shape[2:])),allow_pickle=False)
        return path
    excursions=[]
    forecasts=payload("forecast",bank(case,"reserve",n,fit,excursions=excursions))
    write(root/"readout-extrema.json",{"before_observation_projection":excursions,**FLAGS})
    for name,obj in {"calibration_4b_plan":plan,"memory_rival_fit":fit,"plant_uncertainty_cert":certificate(),
        "opaque_forecasts":{"payload_sha256":sha(forecasts)},"label_commitment":{"assignment_sha256":commitment},
        "eb_extension_config":{"samples":84,"divisor":1},"execution_order":{"blocks":block_ids,
        "arms":np.array(ids)[rows,orders].tolist()}}.items():
        write(signed/(name+".json"),{**obj,**FLAGS})
    custody("sign",root,"freeze",keyfile)
    signals=payload("signal",bank(case,"reserve",n))
    write(signed/"bench_physical_telemetry.json",{"payload_sha256":sha(signals),**FLAGS})
    write(signed/"independence_record.json",{"units":block_ids,"method":"independent synthetic draws",**FLAGS})
    custody("sign",root,"acquisition",keyfile)
    custody("blind",root)
    scores=score_blind(root/"blind",signals,forecasts)
    write(signed/"opaque_scores.json",{"values":scores.tolist(),**FLAGS})
    custody("sign",root,"score",keyfile)
    write(signed/"opened_assignment.json",assignment)
    custody("sign",root,"unblind",keyfile)
    require(hashlib.sha256(json.dumps(read(signed/"opened_assignment.json"),sort_keys=True).encode()).hexdigest()
            ==read(signed/"label_commitment.json")["assignment_sha256"],"BLOCKED_BLINDING_QUARANTINE")
    scores=np.asarray(read(signed/"opaque_scores.json")["values"]).reshape(n,len(ARMS),-1)
    ordered=scores[rows,np.argsort(orders,axis=1)]
    result=adjudicate(case,ordered,fit,plan,block_ids,sha(signed/"independence_record.json"))
    write(root/"result.json",result)
    write(signed/"review_decision.json",{"result_sha256":sha(root/"result.json"),"verdict":result["verdict"],**FLAGS})
    custody("sign",root,"review",keyfile)
    return result
