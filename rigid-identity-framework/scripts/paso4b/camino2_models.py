"""Free simulation and discrete adjoint for the prospectively frozen high-gain plant."""

from dataclasses import dataclass

import numpy as np
from scipy.special import expit

from camino2_design import RADIUS
import opcion1_models as previous

Q, G, GP, C, H = previous.Q, previous.G, previous.G_SENSOR, previous.C, previous.H
L = "R_leaky_bounded"
FAMILIES = (Q,L,G,C,H)
REC = {Q:0,L:5,G:6,GP:6,C:3,H:3}
A = 3*np.eye(2)/16
B = 2*np.eye(2)
W = np.array([[1,-1],[-1,1]])/128


@dataclass
class Batch:
    drive: np.ndarray    # time, units, two inputs
    events: np.ndarray   # time, scalar intervention shared within batch
    window: np.ndarray
    target: np.ndarray | None = None  # time, units


def truth(case):
    if case == "S":
        return Q, np.array([.5,0,0,1.7,1.7,0,0,0,0])
    law,w = previous.truth_weights(case)
    w = w.copy()
    w[6:8] = (1.7,1.7) if law == C else w[6:8]
    if law == G:
        w[-2:] = 1.7
    return law,w


def feature(law,x,m,p,u):
    return previous.read_features(previous.L if law==L else law,x,m,p,u)


def step(law,w,x,m,p,u,meta):
    if law == Q:
        return np.clip(m+(x-p),-RADIUS,RADIUS), ()
    if law != L:
        return previous.update(law,w,x,m,p,x,u,meta)
    alpha,k = meta
    a,b,c = x/.25,u/.20,m/RADIUS
    cand = np.tanh(w[2]*a+w[3]*b+k*c)
    return alpha*m+(1-alpha)*RADIUS*cand, (a,b,c,cand)


def metadata(law,w):
    if law in (C,H):
        return previous.gated_metadata(law,w)
    if law == L:
        return .985*expit(w[:2]), .5*np.tanh(w[4])


def simulate(law,w,batch,*,tape=False,all_times=False):
    n = batch.drive.shape[1]
    x,m,p = (np.zeros((n,2)) for _ in range(3))
    donor_x,donor_m,donor_p = x.copy(),m.copy(),p.copy()
    is_transplant = bool(np.any(batch.events==2))
    if tape and np.any(batch.events):
        raise ValueError("fit trajectories must be uninterrupted")
    observations, design, book = [], [], []
    read = w[REC[law]:]
    meta = metadata(law,w)
    for i,u in enumerate(batch.drive):
        event = batch.events[i]
        if event == 1:
            m = np.zeros_like(m)
        elif event == 2:
            m = donor_m.copy()
        if is_transplant and i<48:
            donor_m,_ = step(law,w,donor_x,donor_m,donor_p,-u,meta)
            donor_p,donor_x = donor_x,donor_x@A.T-u@B.T+donor_m@W.T
        nxt,record = step(law,w,x,m,p,u,meta)
        feat = feature(law,x,nxt,p,u)
        observations.append(feat@read)
        design.append(feat)
        if tape:
            book.append((m,record))
        x,m,p = x@A.T+u@B.T+nxt@W.T,nxt,x
    obs,features = np.asarray(observations),np.asarray(design)
    if not all_times:
        obs,features = obs[batch.window],features[batch.window]
    return obs,features,book


def loss_gradient(law,w,batches,derivative=True):
    value = 0.
    grad = np.zeros(9)
    total_units = sum(batch.drive.shape[1] for batch in batches)
    rw = REC[law]
    meta = metadata(law,w)
    for batch in batches:
        obs,features,book = simulate(law,w,batch,tape=derivative)
        error = obs-batch.target[batch.window]
        scale = 1/(total_units*len(batch.window))
        value += scale*np.sum(error**2)
        if not derivative:
            continue
        d = 2*scale*error
        grad[rw:] += np.einsum("tni,tn->i",features,d)
        if law == Q:
            continue
        read_bar = np.zeros(batch.drive.shape[:2])
        np.add.at(read_bar,batch.window,d)
        dx,dm,dp = (np.zeros_like(batch.drive[0]) for _ in range(3))
        for t in reversed(range(len(batch.drive))):
            m,record = book[t]
            dx0,dm0 = previous.read_adjoint(previous.L if law==L else law,w[rw:],read_bar[t])
            bar = dx@W+dm+dm0
            prior_x = dx@A+dx0+dp
            if law == L:
                alpha,k = meta
                a,b,c,cand = record
                inner = bar*(1-alpha)*RADIUS*(1-cand*cand)
                grad[:2] += np.sum(bar*(m-RADIUS*cand),axis=0)*alpha*(1-alpha/.985)
                grad[2:5] += (np.sum(inner*a),np.sum(inner*b),np.sum(inner*c)*.5*(1-np.tanh(w[4])**2))
                dx,dm,dp = prior_x+inner*w[2]/.25,bar*alpha+inner*k/RADIUS,np.zeros_like(dp)
            else:
                mx,dm,dp,my = previous.memory_adjoint(law,w,m,record,bar,grad,meta)
                dx = prior_x+mx+my
    return float(value),grad


def initialize(law,seed,batches):
    index = previous.SEEDS.index(seed)
    rng = np.random.default_rng(seed)
    cap = .985 if law in (C,L) else 1.
    alpha = min((.70,.955,.999)[index],cap-1e-4)
    logit = np.log(alpha/(cap-alpha))
    if law == Q:
        head = []
    elif law in (G,GP):
        if law == GP:
            head = [(-4.,-2.,1.)[index],(5.,2.,-.1)[index],1.,(1.,2.,4.)[index],
                    (0.,-1.,-4.)[index],1.2]
        else:
            head = [-5.,6.,.6,.7,1.6,.8]
    elif law == L:
        head = [logit,logit,1.,-1.,.1]
    else:
        head = [logit,logit,.001]
    w = np.r_[np.asarray(head)+rng.normal(0,.03,len(head)),np.zeros(9-REC[law])]
    features,targets = [],[]
    for b in batches:
        f = simulate(law,w,b)[1]
        scale = np.sqrt(len(b.window))
        features.append(f.reshape(-1,f.shape[-1])/scale)
        targets.append(b.target[b.window].ravel()/scale)
    w[REC[law]:] = previous.ridge(np.concatenate(features),np.concatenate(targets))
    return w
