"""SISO free-running prediction, rank-one Lur'e port and auditable budgets."""
from dataclasses import dataclass
from fractions import Fraction
from functools import partial
from math import isqrt, prod

import numpy as np
import jax
jax.config.update("jax_enable_x64", True)
import jax.numpy as jnp

from campaign_hysteresis_models import optimize_two_stage

TRAINABLE_BUDGET = 128
OPS_BUDGET = 1024
PREFIX = 32
TAPS_SHARED = 0
SEEDS = (101, 271, 911)
FLAGS = dict(external_support_certified=False, external_holdout_used=False)
CL, FF, FM, LL = "QICN_stop_cl", "QICN_stop_ff", "QICN_stop_ff_matched", "LINEAR_SS"
GR, LE, NX = "R_gru", "R_leaky", "R_narx"
H0 = "QICN_stop_cl_H0"
RIVALS = (GR, LE, NX)


class Blocked(ValueError):
    """Machine-readable reason for a rejected campaign stage."""


def require(condition, verdict):
    if not condition:
        raise Blocked(verdict)


@dataclass(frozen=True)
class Spec:
    family: str
    width: int
    taps: int = TAPS_SHARED
    substeps: int = 1

    @property
    def is_plant(self):
        return self.family in (CL, FF, FM, LL)

    def shapes(self):
        h = self.width
        if self.is_plant:
            parts = [(3,), (3,), (6,), (6,)]
            if h:
                parts += [(6,), (h,)]
            if self.family == CL:
                parts += [(6,), (h,)]
            return parts + [(8 + h + self.taps,)]
        if self.family == GR:
            parts = [(2, 3*h), (h, 3*h), (3*h,)]
        elif self.family == LE:
            parts = [(2,h), (h,h), (h,), (h,)]
        else:
            parts = [(4,h), (h,)]
        return parts + [(h + 2 + self.taps,)]

    @property
    def size(self):
        return sum(prod(shape) for shape in self.shapes())

    def split(self, vector):
        pos, parts = 0, []
        for shape in self.shapes():
            stop = pos + prod(shape)
            parts.append(vector[pos:stop].reshape(shape))
            pos = stop
        return parts

    def operations(self, integrated=False):
        h = self.width
        dot = lambda n: 2*n - 1
        nonlinear = dict(clip_comparisons=0, sigmoid=0, tanh=0)
        if self.is_plant:
            cell = 30
            if h:
                cell += dot(6) + 1 + h
                nonlinear["clip_comparisons"] = 2*h
            if self.family == CL:
                cell += dot(h) + 12
        elif self.family == GR:
            cell = 3*h*(dot(2)+dot(h)+2) + 5*h
            nonlinear.update(sigmoid=2*h,tanh=h)
        elif self.family == LE:
            cell = h*(dot(2)+dot(h)+2) + 3*h
            nonlinear["tanh"] = h
        else:
            cell = h*(dot(4)+1)
            nonlinear["tanh"] = h
        arith = self.substeps*cell + dot(self.shapes()[-1][0]) + int(integrated) + 4
        calls = {k:self.substeps*n for k,n in nonlinear.items()}
        return dict(arithmetic=arith,**calls,total=arith+sum(calls.values()))


def verify_specs(specs):
    require(all(s.family==name and 0<=s.width and s.substeps>=1 and s.taps>=0
                and s.size<=TRAINABLE_BUDGET for name,s in specs.items()),"BLOCKED_HYSTERESIS_BUDGET")
    require(all(s.operations(True)["total"]<=OPS_BUDGET for s in specs.values()),
            "BLOCKED_HYSTERESIS_OPS_BUDGET")
    require(all(s.taps==TAPS_SHARED for s in specs.values()),"BLOCKED_ASYMMETRIC_TAPS")


def make_specs(overrides=None):
    specs = {name:Spec(name,width) for name,width in
             ((CL,30),(FF,30),(FM,48),(LL,0),(GR,5),(LE,9),(NX,21))}
    if overrides:
        specs.update(overrides)
    verify_specs(specs)
    return specs


def initialized(spec, seed):
    rng = np.random.default_rng(seed)
    parts = [rng.normal(0,.18/np.sqrt(shape[0]),shape) for shape in spec.shapes()]
    if spec.is_plant:
        phase = SEEDS.index(seed)
        rho = np.array([[.996,.94,.78],[.999,.98,.88],[.975,.91,.75]])[phase]
        angle = np.array([[.02,.35,1.15],[.005,.18,.65],[.08,.55,1.35]])[phase]
        parts[0] = np.log(rho/(.99995-rho))
        parts[1] = np.arctanh(angle/np.pi)
        if spec.width:
            parts[5] = np.log(np.expm1(np.geomspace(.008,2.5,spec.width)))
        parts[-1] *= .1
    if spec.family == LE:
        parts[3] = np.linspace(-1,4,spec.width)
    return np.concatenate([part.ravel() for part in parts])


def plant_parts(spec, weights):
    parts = spec.split(weights)
    raw_rho, raw_theta, drive, observer = parts[:4]
    rho = .99995*jax.nn.sigmoid(raw_rho)
    theta = np.pi*jnp.tanh(raw_theta)
    a,b = rho*jnp.cos(theta),rho*jnp.sin(theta)
    sensor = parts[4] if spec.width else jnp.zeros(6)
    radii = jax.nn.softplus(parts[5])+1e-6 if spec.width else jnp.zeros(0)
    direction = parts[6] if spec.family==CL else jnp.zeros(6)
    if spec.family==CL:
        raw = parts[7]
        # eps only increases the bound and makes the normalization smooth at zero.
        norm = lambda x:jnp.sqrt(jnp.sum(x.reshape(3,2)**2,axis=1)+1e-24)
        gamma = jnp.sum(norm(sensor)*norm(direction)/(1-rho))
        port = .95*raw/((1+jnp.sum(jnp.abs(raw)))*(1+2*gamma))
    else:
        port = jnp.zeros(spec.width)
    return a,b,drive,observer,sensor,radii,direction,port,parts[-1]


def root_upper(square):
    """Exact rational upper endpoint, with at most one grid step rounding."""
    grid = 1 << 40
    floor = isqrt(square.numerator * grid**2 // square.denominator)
    return Fraction(floor + (Fraction(floor**2,grid**2)<square),grid)


def verify_small_gain(parts, u_cap, x_prefix):
    a,b,drive,observer,sensor,radii,direction,port,readout = map(np.asarray,parts)
    failure = "BLOCKED_SMALL_GAIN_CERTIFICATE"
    require(all(np.isfinite(x).all() for x in (*parts,u_cap,x_prefix))
            and u_cap>=0 and np.all(radii>0),failure)
    f = Fraction.from_float
    norm = lambda v:root_upper(sum(f(float(x))**2 for x in v))
    rho = [norm(row) for row in zip(a,b,strict=True)]
    require(all(r<1 for r in rho),failure)
    drive_norm,sensor_norm,dir_norm,init_norm = [
        [norm(pair) for pair in v.reshape(3,2)] for v in (drive,sensor,direction,x_prefix)
    ]
    gamma = sum(c*d/(1-r) for c,d,r in zip(sensor_norm,dir_norm,rho,strict=True))
    gain = 2*sum(abs(f(float(w))) for w in port)
    product = gamma*gain
    require(product<1,failure)
    cap = sum(abs(f(float(w)))*f(float(r)) for w,r in zip(port,radii,strict=True))
    bibs = [x+(b*f(float(u_cap))+d*cap)/(1-r)
            for x,b,d,r in zip(init_norm,drive_norm,dir_norm,rho,strict=True)]
    fields = dict(rho_max=max(rho),rho_blocks=rho,gamma=gamma,stop_port_gain=gain,
                  gain_product=product,margin=1-product,port_amplitude_cap=cap,
                  bibs_by_block=bibs,u_cap=f(float(u_cap)))
    exact = {k:([str(r) for r in v] if isinstance(v,list) else str(v)) for k,v in fields.items()}
    return dict(exact=exact,rho_max=float(max(rho)),gamma=float(gamma),gain_product=float(product),
                margin=float(1-product),bibs_by_block=[float(v) for v in bibs],
                prefix_state=x_prefix.tolist(),effective_direction=direction.tolist(),effective_port=port.tolist(),
                algorithm="RATIONAL_BLOCK_EUCLIDEAN_GEOMETRIC_SUM_AND_STOP_PLAY_TRAJECTORY_BOUND")


@partial(jax.jit, static_argnums=(0,4,5,6))
def forward(spec, weights, u, prefix, integrated=False, representation="prediction", cut_port=False):
    batch = u.shape[1]
    zero = jnp.zeros((batch,))
    width = spec.width
    parts = spec.split(weights)
    readout = parts[-1]
    is_plant = spec.is_plant
    if is_plant:
        a,b,drive,observer,sensor,radii,direction,port,_ = plant_parts(spec,weights)
        is_closed = spec.family==CL and not cut_port
    if spec.family==LE:
        alpha = .985*jax.nn.sigmoid(parts[3])
        one_minus_alpha = 1.-alpha
        recurrent = .97*parts[1]/jnp.maximum(1.,jnp.max(jnp.sum(jnp.abs(parts[1]),axis=0)))
    if spec.family==GR:
        uz,ur,uc = jnp.split(parts[1],3,axis=1)

    h0 = jnp.zeros((batch,width))
    x0 = jnp.zeros((batch,6))
    lag0 = jnp.zeros((batch,spec.taps))
    state = x0,h0,zero,zero,zero,zero,lag0

    def plant_step(carry, inp):
        x,h,z = carry
        pairs = x.reshape(batch,3,2)
        xr,xi = pairs[:,:,0],pairs[:,:,1]
        rotated = jnp.stack((xr*a-xi*b,xr*b+xi*a),axis=-1)
        x = rotated.reshape(batch,6)+inp[:,None]*drive
        if is_closed:
            x = x+(h@port)[:,None]*direction
        if width:
            z_next = x@sensor
            h = jnp.clip(h+(z_next-z)[:,None],-radii,radii)
            z = z_next
        return x,h,z

    def recurrent_step(h, inp, prev, prev2, prev3):
        d = jnp.stack((inp,prev),axis=1)
        if spec.family == GR:
            xz,xr,xc = jnp.split(d@parts[0]+parts[2],3,axis=1)
            z = jax.nn.sigmoid(xz+h@uz)
            r = jax.nn.sigmoid(xr+h@ur)
            return z*h+(1.-z)*jnp.tanh(xc+(r*h)@uc)
        if spec.family == LE:
            return alpha*h+one_minus_alpha*jnp.tanh(d@parts[0]+h@recurrent+parts[2])
        d = jnp.stack((inp,prev,prev2,prev3),axis=1)
        return jnp.tanh(d@parts[0]+parts[1])

    def step(state, datum):
        x,h,z,prev,prev2,prev3,lag = state
        inp,obs,warm = datum
        if is_plant:
            x,h,z = jax.lax.fori_loop(0,spec.substeps,lambda _,s:plant_step(s,inp),(x,h,z))
            cells = [x,h]
        else:
            h = jax.lax.fori_loop(0,spec.substeps,lambda _,s:recurrent_step(s,inp,prev,prev2,prev3),h)
            cells = [h]
        phi = jnp.concatenate([*cells,inp[:,None],jnp.ones((batch,1)),lag],axis=1)
        yhat = phi@readout
        if integrated:
            yhat = prev+yhat
        if is_plant:
            x = jax.lax.cond(warm,lambda s:s+(obs-yhat)[:,None]*observer,lambda s:s,x)
        nxt = jnp.where(warm,obs,yhat)
        if spec.taps:
            lag = jnp.concatenate((inp[:,None],lag[:,:-1]),axis=1)
        emitted = phi if representation=="features" else x if representation=="state" else yhat
        return (x,h,z,nxt,prev,prev2,lag),emitted

    require(len(prefix)==PREFIX and len(u)>=PREFIX,"BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING")
    padded = jnp.pad(prefix[:,:,0],((0,len(u)-len(prefix)),(0,0)))
    return jax.lax.scan(step,state,(u[:,:,0],padded,jnp.arange(len(u))<len(prefix)))[1]


@partial(jax.jit,static_argnums=(0,5))
def loss(spec, weights, inputs, prefix, targets, integrated):
    pred = forward(spec,weights,inputs,prefix,integrated)[PREFIX:]
    return jnp.mean((pred-targets[:,:,0])**2)


loss_gradient = jax.jit(jax.value_and_grad(loss,argnums=1),static_argnums=(0,5))


def check_gradient(spec, integrated=False, gradient=loss_gradient):
    rng = np.random.default_rng(7131)
    weights = initialized(spec,271)
    inputs = rng.normal(0,.15,(PREFIX+12,2,1))
    obs = rng.normal(0,.1,inputs.shape)
    args = inputs,obs[:PREFIX],obs[PREFIX:],integrated
    grad = np.asarray(gradient(spec,weights,*args)[1])
    eval_diff = jax.jit(jax.vmap(lambda v:loss(spec,v,*args)))
    step = 5e-6
    maximum = 0.
    for start in range(0,len(weights),16):
        ids = np.arange(start,min(start+16,len(weights)))
        delta = np.zeros((len(ids),len(weights)))
        delta[np.arange(len(ids)),ids] = step
        finite = (np.asarray(eval_diff(weights+delta))-np.asarray(eval_diff(weights-delta)))/(2*step)
        maximum = max(maximum,float(np.max(np.abs(finite-grad[ids]))))
    require(np.isfinite(grad).all() and maximum<2e-9,"BLOCKED_ADJOINT")
    return maximum


def fit(spec, train, validation, seed, integrated, progress=None):
    v = initialized(spec,seed)
    u,prefix,y = train
    phi = np.asarray(forward(spec,v,u,prefix,integrated,"features"))[PREFIX:]
    if integrated:
        phi = np.cumsum(phi,axis=0)
        y = y-prefix[-1:]
    x = phi.reshape(-1,phi.shape[-1])
    v[-x.shape[-1]:] = np.linalg.solve(x.T@x+1e-4*len(x)*np.eye(x.shape[-1]),x.T@y.ravel())

    def objective(weights):
        value, grad = loss_gradient(spec,weights,*train,integrated)
        return float(value),np.asarray(grad)

    return optimize_two_stage(v,objective,lambda w:float(loss(spec,w,*validation,integrated)),seed,
                              adam_steps=250,lbfgs_steps=300,progress=progress)
