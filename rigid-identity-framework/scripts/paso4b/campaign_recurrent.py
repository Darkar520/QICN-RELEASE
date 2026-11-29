"""Free-run predictors for archived measurements. Input tensors are time, record, channel.

Observed outputs enter through an explicit prefix argument. The scoring/loss target is
never in the transition signature. All trainable scalars appear in the parameter layout.
"""
from dataclasses import dataclass
from functools import partial
import numpy as np
from scipy.optimize import minimize
import jax
jax.config.update("jax_enable_x64", True)
import jax.numpy as jnp

SEEDS = (101, 271, 911)
FLAGS = dict(external_support_certified=False, external_holdout_used=False)


@dataclass(frozen=True)
class Design:
    family: str
    q: int
    p: int
    width: int
    budget: int
    overhead: int
    taps: int
    direct_readout: bool = True

    def shapes(self):
        h, q, p = self.width, self.q, self.p
        d = 2*q + p
        if self.family == "gru":
            cells = [(d,3*h), (h,3*h), (3*h,)]
        elif self.family == "leaky":
            # Only exogenous drives enter this memory, an invariant for contraction.
            cells = [(2*q,h), (h,h), (h,), (h,)]
        elif self.family == "narx":
            cells = [(d+p,h), (h,)]
        elif self.family == "stop":
            # Stable scalar plant, calibrated drive and positive radii of bilateral stops.
            cells = [(1,), (1,), (h,)]
        else:
            raise ValueError(self.family)
        return cells + [(h + q*int(self.direct_readout) + 1 + self.taps + int(self.family == "stop"), p)]

    @property
    def size(self):
        return sum(int(np.prod(s)) for s in self.shapes())

    def split(self, vector):
        pos, result = 0, []
        for shape in self.shapes():
            end = pos + int(np.prod(shape))
            result.append(vector[pos:end].reshape(shape))
            pos = end
        return result

    @property
    def state_dim(self):
        if self.family == "leaky":
            return self.width + self.q + self.taps
        if self.family == "stop":
            return self.width + 1 + self.taps
        return self.width + 2 * self.p + self.q + self.taps

    @property
    def ops_per_step(self):
        """Exact scalar arithmetic ops (mul/add/sub) per step, plus nonlinear calls separately."""
        h, q, p = self.width, self.q, self.p
        d = 2 * q + p
        feat = self.shapes()[-1][0]
        readout = p * (2 * feat)
        if self.family == "gru":
            return 6 * d * h + 6 * h * h + 8 * h + readout
        if self.family == "leaky":
            return 4 * q * h + 2 * h * h + 5 * h + readout
        if self.family == "narx":
            return 2 * (d + p) * h + h + readout
        return 3 + 3 * h + readout


def design(family, q, p, budget, overhead, equalize=False, direct_readout=True):
    def at(h, taps=0):
        return Design(family,q,p,h,budget,overhead,taps,direct_readout)
    h = 1
    if at(h).size + overhead > budget:
        raise ValueError("BLOCKED_MEMORY_RIVAL_BUDGET")
    while at(h+1).size + overhead <= budget:
        h += 1
    taps = 0
    if equalize:
        if (q,p) != (1,1):
            raise ValueError("matched lag coefficients are specified for SISO")
        taps = budget - overhead - at(h).size
    return at(h,taps)


def initial(spec, seed):
    rng = np.random.default_rng(seed)
    cells = [rng.normal(0,.3/np.sqrt(s[0]),s) for s in spec.shapes()]
    if spec.family == "stop":
        cells[0][:] = 1.
        cells[1][:] = .8
        cells[2][:] = np.log(np.expm1(np.geomspace(.008, 2., spec.width)))
    if spec.family == "leaky":
        cells[3][:] = np.linspace(-1,4,spec.width)
    cells[-1] *= .15
    return np.concatenate([c.ravel() for c in cells])


@partial(jax.jit, static_argnums=(0,5))
def forward(spec, vector, u, prefix, linear, features=False):
    cells = spec.split(vector)
    family, h = spec.family, spec.width
    batch = u.shape[1]
    hidden = jnp.zeros((batch,h))
    delay = jnp.zeros((batch,max(1,spec.taps+1)))
    y0 = prefix[0]
    zero = jnp.zeros((batch,1))
    state = hidden,y0,y0,jnp.zeros_like(u[0]),zero,delay
    if family == "leaky":
        alpha = .985 * jax.nn.sigmoid(cells[3])
        recurrent = .97*cells[1]/jnp.maximum(1.,jnp.max(jnp.sum(jnp.abs(cells[1]),axis=0)))
    if family == "stop":
        radius = jax.nn.softplus(cells[2])
        pole = .9999*jnp.tanh(cells[0])

    def step(s, args):
        mem, prev, prev2, uprev, plant, history = s
        inp, base, obs, use_obs = args
        drives = jnp.concatenate((inp,uprev),axis=-1)
        d = jnp.concatenate((drives,jnp.tanh(prev)),axis=-1)
        if family == "gru":
            xz,xr,xc = jnp.split(d@cells[0]+cells[2],3,axis=-1)
            uz,ur,uc = jnp.split(cells[1],3,axis=-1)
            z = jax.nn.sigmoid(xz + mem@uz)
            r = jax.nn.sigmoid(xr + mem@ur)
            mem = z*mem + (1.-z)*jnp.tanh(xc+(r*mem)@uc)
        elif family == "leaky":
            mem = alpha*mem+(1.-alpha)*jnp.tanh(drives@cells[0]+mem@recurrent+cells[2])
        elif family == "narx":
            lag = jnp.concatenate((d,jnp.tanh(prev2)),axis=-1)
            mem = jnp.tanh(lag@cells[0]+cells[1])
        else:
            old = plant
            plant = pole*old+cells[1]*inp
            mem = jnp.clip(mem + plant-old,-radius,radius)
        cols = [mem,jnp.ones_like(inp[:,:1]),history[:,:spec.taps]]
        if spec.direct_readout:
            cols.append(inp)
        if family == "stop":
            cols.append(plant)
        phi = jnp.concatenate(cols,axis=-1)
        yhat = base + phi@cells[-1]
        new = mem,jnp.where(use_obs,obs,yhat),prev,inp,plant,jnp.concatenate((inp[:,:1],history[:,:-1]),axis=-1)
        return new, (phi if features else yhat)
    # Inputs to this scan contain exactly the prefix and synthetic zeros thereafter.
    padded = jnp.pad(prefix,((0,len(u)-len(prefix)),(0,0),(0,0)))
    return jax.lax.scan(step,state,(u,linear,padded,jnp.arange(len(u))<len(prefix)))[1]


@partial(jax.jit, static_argnums=(0,))
def loss(spec, vec, u, prefix, target, base):
    pred = forward(spec,vec,u,prefix,base)[len(prefix):]
    return jnp.mean((pred-target)**2)


loss_grad = jax.jit(jax.value_and_grad(loss,argnums=1),static_argnums=(0,))


def check_gradient(spec):
    # Complete coordinate test on a smooth small fixture with identical dimensionality.
    rng = np.random.default_rng(7131)
    v = initial(spec,271)
    u = rng.normal(0,.16,(11,2,spec.q))
    y = rng.normal(0,.11,(11,2,spec.p))
    args = u,y[:3],y[3:],np.zeros_like(y)
    grad = np.asarray(loss_grad(spec,v,*args)[1])
    step = 5e-6
    # Chunked vectorization bounds fixture memory at the largest B parameter budget.
    largest = 0.
    diff = jax.jit(jax.vmap(lambda x: loss(spec,x,*args)))
    for start in range(0,len(v),16):
        ids = np.arange(start,min(start+16,len(v)))
        delta = np.zeros((len(ids),len(v)))
        delta[np.arange(len(ids)),ids] = step
        numeric = (np.asarray(diff(v+delta))-np.asarray(diff(v-delta)))/(2*step)
        largest = max(largest,float(np.max(np.abs(numeric-grad[ids]))))
    if largest >= 2e-9 or not np.isfinite(grad).all():
        raise ValueError(f"BLOCKED_ADJOINT {largest}")
    return largest


def fit_seed(spec, train, valid, seed, minimum, maximum, progress=None):
    v = initial(spec,seed)
    u,prefix,target,base = train
    phi = np.asarray(forward(spec,v,u,prefix,base,True))[len(prefix):].reshape(-1,spec.shapes()[-1][0])
    residual = (target-base[len(prefix):]).reshape(-1,spec.p)
    readout = np.linalg.solve(phi.T@phi + 1e-4*len(phi)*np.eye(phi.shape[1]),phi.T@residual)
    v[-readout.size:] = readout.ravel()
    def objective(x):
        val,grad = loss_grad(spec,x,*train)
        return float(val),np.asarray(grad)
    return optimize(v,objective,lambda x:float(loss(spec,x,*valid)),seed,minimum,maximum,progress)


def optimize(v,objective,validation,seed,minimum,maximum,progress):
    cache = {}
    def evaluated(x):
        if "x" not in cache or not np.array_equal(cache["x"],x):
            cache["x"] = x.copy()
            cache["loss_grad"] = objective(x)
        return cache["loss_grad"]
    val,g = evaluated(v)
    curve = []
    previous = v.copy()
    def accepted(x):
        nonlocal previous
        dist = float(np.linalg.norm(x-previous))
        if dist > 0:
            l, grad = evaluated(x)
            curve.append([len(curve)+1,l,float(np.linalg.norm(grad)),dist])
            previous = x.copy()
            if progress and len(curve)%50==0:
                progress(curve[-1])
    res = minimize(evaluated,v,method="L-BFGS-B",jac=True,callback=accepted,
                   options=dict(maxiter=maximum,ftol=0.,gtol=1e-10,maxls=45,maxcor=15))
    final,gfinal = evaluated(res.x)
    gfinal_norm = float(np.linalg.norm(gfinal))
    min_met = len(curve) >= minimum
    exact_conv = bool(res.success and gfinal_norm <= 1e-7 and float(np.linalg.norm(res.x - v)) > 1e-8)
    effective_met = bool(min_met or exact_conv)
    return dict(weights=res.x.tolist(),seed=seed,validation_mse=validation(res.x),
                accepted_steps=len(curve),minimum_steps_met=min_met,
                converged_exact=exact_conv,effective_optimization_met=effective_met,
                stagnated_early=not effective_met,
                initial_loss=val,final_loss=final,initial_grad_norm=float(np.linalg.norm(g)),
                final_grad_norm=gfinal_norm,movement=float(np.linalg.norm(res.x-v)),
                status=str(res.message),converged=bool(res.success),curve=curve,**FLAGS)
