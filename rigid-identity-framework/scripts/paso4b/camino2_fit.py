"""Uniform calibration for all three synthetic truths. No reserve input is accepted."""

import json
from pathlib import Path

import jax
jax.config.update("jax_enable_x64", True)
import jax.numpy as jnp
import numpy as np
from scipy.optimize import least_squares, minimize

from camino2_design import D2, R2, FLAGS, NOISE, source, waveform
from camino2_models import A,B,W,C,G,GP,H,L,Q,Batch,REC,initialize,loss_gradient,metadata,simulate,truth
from opcion1_models import SEEDS,ridge


def calibration(case,split):
    assert split in ("training","validation","gradient")
    count = {"training":24,"validation":16,"gradient":4}[split]
    rng = source(case,split)
    # Independently varied dwell, reversal and differential excitation at zero preparation.
    drives = np.repeat(rng.uniform(-.195,.195,(12,count,2)),4,axis=0)
    drives[16:24] = 0
    drives[32:40] = 0
    short = Batch(drives,np.zeros(48,int),np.arange(2,48))
    batches = [short]
    if split == "training":
        for arm in (*D2,*R2):
            realizations = [waveform(arm,(-1)**i,rng.uniform(.98,1.)) for i in range(4)]
            batches.append(Batch(np.stack([r[0] for r in realizations],axis=1),
                                 realizations[0][2],realizations[0][1]))
    law,w = truth(case)
    for batch in batches:
        clean = simulate(law,w,batch,all_times=True)[0]
        batch.target = clean + rng.uniform(-NOISE,NOISE,clean.shape)
    return batches


def compiled_objective(law,batches,*,least_squares_form=False):
    # Each physical arm has the same total weight, independent of length.
    length = max(len(b.drive) for b in batches)
    controls,targets,weights = [],[],[]
    for b in batches:
        extra = length-len(b.drive)
        controls.append(np.pad(b.drive,((0,extra),(0,0),(0,0))))
        targets.append(np.pad(b.target,((0,extra),(0,0))))
        mask = np.zeros((length,b.drive.shape[1]))
        np.add.at(mask,b.window,1/len(b.window))
        weights.append(mask)
    u = jnp.asarray(np.concatenate(controls,axis=1))
    target = jnp.asarray(np.concatenate(targets,axis=1))
    weight = jnp.asarray(np.concatenate(weights,axis=1)/u.shape[1])
    sigma = jax.nn.sigmoid
    def objective(w):
        def step(carry,ut):
            x,m,p = carry
            if law==L:
                alpha=.985*sigma(w[:2])
                cand=jnp.tanh(w[2]*x/.25+w[3]*ut/.20+.5*jnp.tanh(w[4])*m/.125)
                nxt=alpha*m+(1-alpha)*.125*cand
                read=w[5]+w[6]*x.mean(axis=1)+nxt@w[7:9]
            elif law in (G,GP):
                a,v=x/.25,ut/.20
                z=sigma(w[0]+w[1]*(a*a+v*v))
                if law==GP:
                    drive=w[3]*(a+v)+w[4]*(p/.25+v)
                    gate=sigma(w[2]+drive+m/.125)
                else:
                    gate=sigma(w[2]+w[3]*(a+v+m/.125))
                    drive=w[4]*(a+v)
                nxt=(1-z)*m+z*.125*jnp.tanh(drive+w[5]*gate*m/.125)
                read=w[6]+nxt@w[7:9]
            else:
                alpha=(.985 if law==C else 1.)*sigma(w[:2])
                beta=.004*jnp.tanh(w[2])/(.125*jnp.sqrt(w[6:8]**2+1e-8).sum()+.0001) if law==C else w[2]
                direct=w[3]+x@w[4:6]+w[8]*ut.mean(axis=1)
                pre=alpha*m+(x-p)+.125*jnp.tanh(beta*(direct+m@w[6:8]-.5))[:,None]
                nxt=.003*(jax.nn.softplus((pre+.125)/.003)-jax.nn.softplus((pre-.125)/.003))-.125
                read=direct+nxt@w[6:8]
            return (x@A.T+ut@B.T+nxt@W.T,nxt,x),read
        z=jnp.zeros((u.shape[1],2))
        _,obs=jax.lax.scan(step,(z,z,z),u)
        if least_squares_form:
            return ((obs-target)*jnp.sqrt(weight)).reshape(-1)
        return jnp.sum(weight*(obs-target)**2)
    if least_squares_form:
        residual = jax.jit(objective)
        jacobian = jax.jit(jax.jacfwd(objective))
        return lambda w: np.asarray(residual(w)), lambda w: np.asarray(jacobian(w))
    fn=jax.jit(jax.value_and_grad(objective))
    def host(w):
        val,grad=fn(w)
        return float(val),np.asarray(grad)
    return host


def baseline_features(b):
    x=np.zeros_like(b.drive[0])
    rows=[]
    for u in b.drive:
        rows.append(np.column_stack((np.ones(len(x)),x,u)))
        x=x@A.T+u@B.T
    return np.asarray(rows)


def baselines(train,validation):
    linear,lag,targets,next_y=[],[],[],[]
    for b in train:
        f=baseline_features(b)
        linear.append(f.reshape(-1,5))
        lag.append(np.concatenate((f[1:],b.target[:-1,:,None]),axis=2).reshape(-1,6))
        targets.extend(b.target.ravel())
        next_y.extend(b.target[1:].ravel())
    linear_read=ridge(np.concatenate(linear),np.array(targets))
    xlag=np.concatenate(lag)
    ar=ridge(xlag,np.array(next_y))
    if abs(ar[-1])>.999:
        coef=np.clip(ar[-1],-.999,.999)
        ar=np.r_[ridge(xlag[:,:-1],np.array(next_y)-coef*xlag[:,-1]),coef]
    v=validation[0]
    f=baseline_features(v)
    last=np.full(f.shape[1],.5)
    predicted=[]
    for ft in f:
        last=ft@ar[:-1]+ar[-1]*last
        predicted.append(last)
    return {"MEAN":np.full(v.target.shape,np.mean(targets)), "ARX":np.asarray(predicted),
            "LINEAR_NO_MEMORY":f@linear_read}


def metrics(target,predicted):
    return {"nrmse":float(np.mean(np.sqrt(np.mean((target-predicted)**2,axis=0)))),
            "vr":float(1-np.mean((target-predicted)**2)/np.var(target)),
            "variance_ratio":float(np.var(predicted)/np.var(target))}


def fit(case,out):
    train,valid=calibration(case,"training"),calibration(case,"validation")
    v=valid[0]
    target=v.target[v.window]
    refs={k:metrics(target,p[v.window]) for k,p in baselines(train,valid).items()}
    ceiling=min(item["nrmse"] for item in refs.values())
    selected,checks,history={},{},[]
    for family,laws in [(Q,[Q]),(L,[L]),(G,[GP,G]),(C,[C]),(H,[H])]:
        accepted=[]
        for law in laws:
            fn=None if law==Q else compiled_objective(law,train)
            for seed in (SEEDS[:1] if law==Q else SEEDS):
                initial=initialize(law,seed,train)
                curve=[]
                if law==Q:
                    w=initial
                    conv=True
                else:
                    if law not in checks:
                        test=calibration(case,"gradient")
                        w0=np.linspace(-.32,.46,9)
                        expected=compiled_objective(law,test)(w0)[1]
                        independent=loss_gradient(law,w0,test)[1]
                        central=np.array([(loss_gradient(law,w0+h,test,False)[0]-
                                           loss_gradient(law,w0-h,test,False)[0])/2e-6 for h in np.eye(9)*1e-6])
                        checks[law]=float(max(np.abs(expected-central).max(),np.abs(expected-independent).max()))
                        if checks[law]>=2e-9:
                            raise ValueError(("BLOCKED_CAMINO2_ADJOINT",law,checks[law]))
                    def callback(w):
                        f,g=fn(w)
                        curve.append([f,float(np.max(np.abs(g)))])
                    callback(initial)
                    res=minimize(fn,initial,jac=True,method="L-BFGS-B",callback=callback,
                                 options={"maxiter":600,"maxls":40,"ftol":1e-13,"gtol":1e-7})
                    w=res.x
                    conv=bool(res.success and curve[-1][1]<=max(1e-7,.1*curve[0][1])
                              and np.linalg.norm(w[:REC[law]]-initial[:REC[law]])>1e-8)
                diag=metrics(target,simulate(law,w,v)[0])
                eligible=conv and (law==Q or (diag["nrmse"]<ceiling and diag["vr"]>=.1 and diag["variance_ratio"]>=.1))
                row={"law":law,"seed":seed,"weights":w.tolist(),"quality":diag,"qualified":eligible,
                     "converged":conv,"movement":float(np.linalg.norm((w-initial)[:REC[law]])),"curve":curve}
                history.append(row)
                print(case,law,seed,diag["nrmse"],ceiling,eligible,flush=True)
                if eligible:
                    accepted.append(row)
        if accepted:
            selected[family]=min(accepted,key=lambda item:item["quality"]["nrmse"])
    verdict="FIT_READY" if len(selected)==5 else "BLOCKED_WEAK_MEMORY_RIVAL"
    rec={**FLAGS,"regime":case,"train_policy":"uniform_from_zero_v1","verdict":verdict,"models":selected,
         "baselines":refs,"adjoint_errors":checks,"attempts":history}
    out.write_text(json.dumps(rec,sort_keys=True,allow_nan=False),encoding="utf8")
    return verdict


def refine(case,first,out):
    source_record=json.loads(first.read_bytes())
    assert source_record["regime"]==case and not out.exists()
    train,v=calibration(case,"training"),calibration(case,"validation")[0]
    ceiling=min(row["nrmse"] for row in source_record["baselines"].values())
    attempts=source_record["attempts"]
    for law in (GP,G):
        if any(row["law"]==law and row["qualified"] for row in attempts):
            continue
        short=compiled_objective(law,train[:1],least_squares_form=True)
        full=compiled_objective(law,train,least_squares_form=True)
        for seed in SEEDS:
            initial=initialize(law,seed,train[:1])
            s=least_squares(short[0],initial,jac=short[1],x_scale="jac",max_nfev=400,
                            ftol=1e-12,xtol=1e-12,gtol=1e-8)
            curve=[]
            def jac_at(w):
                j=full[1](w)
                residual=full[0](w)
                curve.append([float(residual@residual),float(np.max(np.abs(2*j.T@residual)))])
                return j
            raw=least_squares(full[0],s.x,jac=jac_at,x_scale="jac",max_nfev=750,
                              ftol=1e-12,xtol=1e-12,gtol=1e-8)
            w=raw.x
            diag=metrics(v.target[v.window],simulate(law,w,v)[0])
            move=float(np.linalg.norm((w-initial)[:REC[law]]))
            conv=bool(raw.success and curve[-1][1]<=max(1e-7,.1*curve[0][1]) and move>1e-8)
            ok=conv and diag["nrmse"]<ceiling and diag["vr"]>=.1 and diag["variance_ratio"]>=.1
            row={"law":law,"seed":seed,"weights":w.tolist(),"quality":diag,"qualified":ok,"converged":conv,
                 "movement":move,"curve":curve,"optimizer":"trust_region","status":raw.message,
                 "short_evaluations":s.nfev,"full_evaluations":raw.nfev}
            attempts.append(row)
            print(case,law,seed,"TRF",diag["nrmse"],curve[-1][1],ok,flush=True)
    candidates=[a for a in attempts if a["law"] in (GP,G) and a["qualified"]]
    if candidates:
        source_record["models"][G]=min(candidates,key=lambda a:a["quality"]["nrmse"])
    previous_candidates=[a for a in candidates if a["law"]==GP]
    if previous_candidates:
        source_record["previous_sensor_diagnostic"]=min(previous_candidates,key=lambda a:a["quality"]["nrmse"])
    ok=len(source_record["models"])==5 and bool(previous_candidates)
    source_record["verdict"]="FIT_READY" if ok else "BLOCKED_WEAK_MEMORY_RIVAL"
    out.write_text(json.dumps(source_record,sort_keys=True,allow_nan=False),encoding="utf8")
    return source_record["verdict"]


if __name__=="__main__":
    import sys
    from pathlib import Path
    destination=Path(sys.argv[2])
    if destination.exists():
        raise FileExistsError(destination)
    verdict=refine(sys.argv[1],Path(sys.argv[3]),destination) if len(sys.argv)==4 else fit(sys.argv[1],destination)
    raise SystemExit(0 if verdict=="FIT_READY" else 2)
