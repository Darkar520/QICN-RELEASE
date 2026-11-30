"""Collocated midpoint oscillators with exact scalar stop proximal steps."""
from dataclasses import dataclass
from fractions import Fraction
from functools import partial

import jax
jax.config.update("jax_enable_x64", True)
import jax.numpy as jnp
import numpy as np

from campaign_hysteresis_models import optimize_two_stage
from closed_loop_stop_models import FLAGS, OPS_BUDGET, PREFIX, SEEDS, TRAINABLE_BUDGET, require

PASSIVE = "QICN_stop_passive"
CERTIFICATE = "BLOCKED_PASSIVITY_CERTIFICATE"
STOP_COUNT = 8


@dataclass(frozen=True)
class Spec:
    blocks: int = 3
    taps: int = 0
    substeps: int = 1

    @property
    def width(self):
        return self.blocks*(2+STOP_COUNT)+2+self.taps

    @property
    def size(self):
        return self.blocks*(5+2*STOP_COUNT)+self.width

    def operations(self):
        # Arithmetic: 2 prefix sums, suffix reconstruction, breakpoint evaluation,
        # two dot/affine maps, one scalar solve and the oscillator update.
        # Logic: fixed 24 compare/exchange pairs (1 compare + 4 selects),
        # selecting the feasible index, sign and the projection.
        arithmetic = self.blocks*self.substeps*133 + (2*self.width-1)+4
        logic = self.blocks*self.substeps*166
        # Prefix observer uses an error computed once, two scale-adds per block.
        return dict(arithmetic=arithmetic,comparisons_and_selects=logic,
                    free_total=arithmetic+logic,prefix_total=arithmetic+logic+1+4*self.blocks)

    def split(self, w):
        return w[:-self.width].reshape(self.blocks,5+2*STOP_COUNT),w[-self.width:]


def check_spec(spec):
    require(spec.blocks>=1 and spec.taps>=0 and spec.substeps>=1 and spec.size<=TRAINABLE_BUDGET,
            "BLOCKED_HYSTERESIS_BUDGET")
    require(spec.operations()["prefix_total"]<=OPS_BUDGET,"BLOCKED_HYSTERESIS_OPS_BUDGET")
    require(spec.taps==0,"BLOCKED_ASYMMETRIC_TAPS")
    return spec


def make_spec(**changes):
    return check_spec(Spec(**changes))


def initialize(spec, seed):
    rng = np.random.default_rng(seed)
    shift = SEEDS.index(seed)
    centers = ((.996,.94,.78),(.999,.98,.88),(.975,.91,.75))[shift]
    phase = ((.035,.35,1.15),(.018,.18,.65),(.08,.55,1.35))[shift]
    parts = rng.normal(0,.1,(spec.blocks,5+2*STOP_COUNT))
    rho = np.resize(centers,spec.blocks)
    theta = np.resize(phase,spec.blocks)
    parts[:,0] = np.log(rho/(.99995-rho))
    parts[:,1] = np.log((theta-.004)/(2.8-theta))
    parts[:,2] += .35
    parts[:,5:5+STOP_COUNT] = np.log(np.expm1(np.geomspace(.015,1.3,STOP_COUNT)))
    parts[:,5+STOP_COUNT:] -= 3.
    return np.r_[parts.ravel(),rng.normal(0,.01,spec.width)]


def decode(spec, w):
    blocks,readout = spec.split(w)
    rho = .99995*jax.nn.sigmoid(blocks[:,0])
    angle = .004+2.796*jax.nn.sigmoid(blocks[:,1])
    term = 4*rho*jnp.sin(angle/2)**2
    denominator = (1+rho)**2-term
    stiffness = 4*((1-rho)**2+term)/denominator
    damping = 4*(1-rho**2)/denominator
    radii = 1e-6+jax.nn.softplus(blocks[:,5:5+STOP_COUNT])
    weights = jax.nn.softplus(blocks[:,5+STOP_COUNT:])
    return stiffness,damping,blocks[:,2],blocks[:,3:5],radii,weights,-1,readout


def sorting_stages(width):
    stages = []
    k = 2
    while k <= width:
        h = k//2
        while h:
            left = np.asarray([i for i in range(width) if i < (i^h)])
            right = left^h
            ascending = (left&k)==0
            first = np.where(ascending,left,right)
            second = np.where(ascending,right,left)
            stages.append((first,second,np.argsort(np.r_[first,second])))
            h //= 2
        k *= 2
    return tuple(stages)


STAGES = sorting_stages(STOP_COUNT)


def sort_pairs(keys, weights):
    for left,right,reorder in STAGES:
        x,y = keys[...,left],keys[...,right]
        a,b = weights[...,left],weights[...,right]
        # Ties use a deterministic permutation, preserving both weights.
        keep = x<=y
        keys = jnp.concatenate((jnp.where(keep,x,y),jnp.where(keep,y,x)),axis=-1)[...,reorder]
        weights = jnp.concatenate((jnp.where(keep,a,b),jnp.where(keep,b,a)),axis=-1)[...,reorder]
    return keys,weights


def proximal(a, b, memory, radii, weight):
    """Solve a*d + dot(weight, clip(memory+d)) = b without iteration."""
    weight = jnp.broadcast_to(weight,memory.shape)
    residual = b-jnp.sum(weight*memory,axis=-1)
    sign = jnp.where(residual<0.,-1.,1.)
    magnitude = sign*residual
    slack = radii-sign[...,None]*memory
    knots,weights = sort_pairs(slack,weight)
    cumulative_weight = jnp.cumsum(weights,axis=-1)
    cumulative_force = jnp.cumsum(weights*knots,axis=-1)
    free = cumulative_weight[...,-1:]-cumulative_weight
    at_knots = a[...,None]*knots+cumulative_force+knots*free
    supported = jnp.where(at_knots<=magnitude[...,None],jnp.arange(1,STOP_COUNT+1),0)
    active = jnp.max(supported,axis=-1,keepdims=True)
    paid = jnp.take_along_axis(jnp.pad(cumulative_force,[(0,0)]*(memory.ndim-1)+[(1,0)]),active,axis=-1)
    tail = jnp.take_along_axis(jnp.concatenate((cumulative_weight[...,-1:],free),axis=-1),active,axis=-1)
    displacement = sign*((magnitude-paid[...,0])/(a+tail[...,0]))
    return displacement,jnp.clip(memory+displacement[...,None],-radii,radii)


def transition(x, v, memory, force, k, damping, r, weight):
    a = 2+damping+k/2
    b = 2*v-k*x+force
    d,m_next = proximal(a,b,memory,r,weight)
    return x+d,2*d-v,m_next


def _solve(matrix, rhs):
    augmented = [list(row)+[b] for row,b in zip(matrix,rhs,strict=True)]
    for i in range(len(augmented)):
        pivot = next((j for j in range(i,len(augmented)) if augmented[j][i]),None)
        require(pivot is not None,CERTIFICATE)
        augmented[i],augmented[pivot] = augmented[pivot],augmented[i]
        divisor = augmented[i][i]
        augmented[i] = [v/divisor for v in augmented[i]]
        for j,row in enumerate(augmented):
            if j!=i:
                factor = row[i]
                augmented[j] = [v-factor*w for v,w in zip(row,augmented[i],strict=True)]
    return [row[-1] for row in augmented]


def _plant_certificate(k, damping, force):
    stiffness = 2+damping+k/2
    a,b,c,d = 1-k/stiffness,2/stiffness,-2*k/stiffness,4/stiffness-1
    system = [
        (1-a*a,-2*a*c,-c*c),
        (-a*b,1-a*d-b*c,-c*d),
        (-b*b,-2*b*d,1-d*d),
    ]
    p,q,s = _solve(system,[Fraction(1),Fraction(0),Fraction(1)])
    residual = [
        sum(h*x for h,x in zip(row,(p,q,s),strict=True))-target
        for row,target in zip(system,(1,0,1),strict=True)
    ]
    det = p*s-q*q
    require(p>0 and det>0 and not any(residual),CERTIFICATE)
    trace = p+s
    require(trace>1,CERTIFICATE)
    return {"A":[[str(a),str(b)],[str(c),str(d)]],
            "B":[str(1/stiffness),str(2/stiffness)],
            "P":[[str(p),str(q)],[str(q),str(s)]],
            "P_determinant":str(det),"P_minus_ATPA":[[1,0],[0,1]],
            "contraction_squared_upper":str(1-1/trace),"memory_force_cap":str(force),
            "effective_stiffness":str(k),"effective_damping":str(damping),
            "rho":float(max(np.abs(np.linalg.eigvals([[float(a),float(b)],[float(c),float(d)]]))))}


def certificate(effective):
    k,damping,drive,observer,radius,weight,sign,readout = effective
    require(sign==-1 and all(np.isfinite(x).all() for x in (k,damping,drive,observer,radius,weight,readout))
            and np.all(np.asarray(k)>0) and np.all(np.asarray(damping)>0)
            and np.all(np.asarray(radius)>0) and np.all(np.asarray(weight)>=0),CERTIFICATE)
    f = lambda x:Fraction.from_float(float(x))
    rows = []
    for i in range(len(k)):
        gain = [f(w) for w in weight[i]]
        radii = [f(r) for r in radius[i]]
        cap = sum(w*r for w,r in zip(gain,radii,strict=True))
        rows.append(dict(_plant_certificate(f(k[i]),f(damping[i]),cap),
                         weights=list(map(str,gain)),radii=list(map(str,radii)),drive=str(f(drive[i]))))
    return dict(blocks=rows,sign=sign,storage="(v^2+k*x^2+sum(alpha*m^2))/2",
                balance="delta_storage <= force*displacement - D*displacement^2 - storage(delta_m)",
                ell_infinity_gain_cap_applied=False,**FLAGS)


@partial(jax.jit,static_argnums=(0,4,5))
def forward(spec, parameters, inputs, prefix, representation="prediction", cut=False):
    require(len(prefix)==PREFIX,"BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING")
    k,D,B,L,r,weight,_,readout = decode(spec,parameters)
    if cut:
        weight = jnp.zeros_like(weight)
    batch = inputs.shape[1]
    zero = jnp.zeros((batch,spec.blocks))
    initial = zero,zero,jnp.zeros((batch,spec.blocks,STOP_COUNT)),jnp.zeros((batch,spec.taps))
    padding = jnp.pad(prefix[:,:,0],((0,len(inputs)-PREFIX),(0,0)))

    def step(state, observation):
        x,v,memory,lag = state
        u,y,warm = observation
        force = u[:,None]*B
        X,V,M = jax.lax.fori_loop(0,spec.substeps,lambda _,s:transition(*s,force,k,D,r,weight),(x,v,memory))
        phi = jnp.concatenate((X,V,M.reshape(batch,-1),u[:,None],jnp.ones((batch,1)),lag),axis=1)
        yhat = phi@readout
        delta = X-x
        m_change = M-memory
        q = jnp.sum(M*weight,axis=-1)
        if representation=="trace":
            old = (v*v+k*x*x+jnp.sum(weight*memory**2,axis=-1))/2
            new = (V*V+k*X*X+jnp.sum(weight*M**2,axis=-1))/2
            slack = new-old-force*delta+D*delta**2+jnp.sum(weight*m_change**2,axis=-1)/2
            value = (yhat,force,q,slack,jnp.abs(M)==r)
        elif representation=="features":
            value = phi
        else:
            value = yhat
        X,V = jax.lax.cond(warm,lambda z:(z[0]+(y-yhat)[:,None]*L[:,0],
                                          z[1]+(y-yhat)[:,None]*L[:,1]),lambda z:z,(X,V))
        if spec.taps:
            lag = jnp.concatenate((u[:,None],lag[:,:-1]),axis=-1)
        return (X,V,M,lag),value

    return jax.lax.scan(step,initial,(inputs[:,:,0],padding,jnp.arange(len(inputs))<PREFIX))[1]


@partial(jax.jit,static_argnums=(0,))
def loss(spec, w, inputs, prefix, target):
    return jnp.mean((forward(spec,w,inputs,prefix)[PREFIX:]-target[:,:,0])**2)


loss_gradient = jax.jit(jax.value_and_grad(loss,argnums=1),static_argnums=(0,))


def check_gradient(spec, gradient=loss_gradient):
    rng = np.random.default_rng(4199)
    w = initialize(spec,271)
    inputs = rng.normal(0,.24,(PREFIX+10,2,1))
    measured = rng.normal(0,.11,inputs.shape)
    args = inputs,measured[:PREFIX],measured[PREFIX:]
    grad = np.asarray(gradient(spec,w,*args)[1])
    evaluate = jax.jit(jax.vmap(lambda p:loss(spec,p,*args)))
    h = 4e-6
    maximum = 0.
    for i in range(0,len(w),12):
        perturbation = h*np.eye(len(w))[i:i+12]
        finite = (np.asarray(evaluate(w+perturbation))-np.asarray(evaluate(w-perturbation)))/(2*h)
        maximum = max(maximum,float(np.max(np.abs(finite-grad[i:i+12]))))
    require(np.isfinite(grad).all() and maximum<2e-9,"BLOCKED_ADJOINT")
    return maximum


def fit(spec, train, validation, seed, progress=None):
    w = initialize(spec,seed)
    u,prefix,y = train
    features = np.asarray(forward(spec,w,u,prefix,"features"))[PREFIX:].reshape(-1,spec.width)
    w[-spec.width:] = np.linalg.solve(features.T@features+1e-4*len(features)*np.eye(spec.width),
                                      features.T@y.ravel())

    def objective(weights):
        value,gradient = loss_gradient(spec,weights,*train)
        return float(value),np.asarray(gradient)

    return optimize_two_stage(w,objective,lambda weights:float(loss(spec,weights,*validation)),
                              seed,adam_steps=250,lbfgs_steps=300,progress=progress)
