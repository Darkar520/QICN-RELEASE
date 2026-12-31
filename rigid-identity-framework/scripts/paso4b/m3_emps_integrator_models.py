"""BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false"""
import sys
if sys.flags.no_site:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)

import os
for library in ("OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS", "OMP_NUM_THREADS", "BLIS_NUM_THREADS"):
    os.environ[library] = "1"

from dataclasses import dataclass
import numpy as np
from scipy.optimize import lsq_linear, minimize
from scipy.special import expit

N = 32
STEPS = 12
SEEDS = (101, 271, 811)
TOL = 1e-11
POLICY = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false"


class Blocked(ValueError):
    pass


def require(ok, reason):
    if not ok:
        raise Blocked(reason)


def budget(params, ops):
    require(0 < params <= 128 and 0 < ops <= 1024, "BLOCKED_BUDGET_EXCEEDED")
    return dict(params=int(params), ops_per_step=int(ops), taps_shared=0, prefix=N)


def m3_cost(k):
    # Conservative scalar upper bound per inference step. Both signs use at
    # most k sorted breakpoints. Charge k² comparisons for insertion sort.
    # Include prefix feedback, force map, port, energy and residual monitor.
    single = 132 + 58*k + k*k
    # Count the extra shadow step and the incremental certificate even though
    # only the predictor is used in suffix simulation.
    return dict(**budget(2*k+5, 2*single + 64 + 12*k), free_ops=single)


@dataclass(frozen=True)
class Plant:
    r: np.ndarray
    a: np.ndarray
    damping: float
    gain: float = 1.
    bias: float = 0.
    kp: float = .8
    ld: float = .7

    def __post_init__(self):
        m3_cost(len(self.r))
        require(self.a.shape == self.r.shape and np.all(self.a >= 0) and
                np.all(self.r > 0) and self.damping >= 0 and self.kp > 0
                and self.ld >= 0, "BLOCKED_PASSIVITY")


def pure_disp(r, a, m, slope, rhs):
    """Exact active-set solution. Reflect negative motion, then visit each upper kink once."""
    direction = 1. if rhs >= a @ m else -1.
    gap = r - direction*m
    residual = direction*(rhs - a @ m)
    den = slope + a.sum()
    # Stable insertion order on ties, fixed comparison bound.
    order = []
    for i in range(len(gap)):
        j = len(order)
        while j and gap[i] < gap[order[j-1]]:
            j -= 1
        order.insert(j, i)
    for i in order:
        if residual <= den*gap[i]:
            break
        residual -= a[i]*gap[i]
        den -= a[i]
    return direction*(residual/den)


def storage(v, m, a):
    return .5*(v*v + a @ (m*m))


def advance(P, state, u, observed=None, corrupt=False):
    x, v, m = state
    slope, rhs = 2+P.damping, 2*v+u
    if observed is not None:
        left, right = observed
        slope += P.kp/2 + P.ld
        rhs += P.kp*((left+right)/2-x) + P.ld*(right-left)
    d = pure_disp(P.r, P.a, m, slope, rhs) + (.01 if corrupt else 0.)
    X, V, M = x+d, 2*d-v, np.clip(m+d, -P.r, P.r)
    f = u
    if observed is not None:
        f += P.kp*((left+right)-(x+X))/2 + P.ld*((right-left)-d)
    residual = abs((2+P.damping)*d + P.a @ M - 2*v - f)
    excess = storage(V, M, P.a)-storage(v, m, P.a) - f*d + P.damping*d*d + storage(0, M-m, P.a)
    require(excess <= TOL and residual <= TOL and np.all(abs(M) <= P.r), "BLOCKED_PASSIVITY")
    return (X, V, M), residual, excess


def error_energy(P, plant, observer):
    x, v, m = plant
    y, w, n = observer
    return .5*P.kp*(x-y)**2 + storage(v-w, m-n, P.a)


def lyapunov(P, old, new, observed):
    """For measured data charge mismatch work. It vanishes for the exact M3 plant."""
    (x, _, m), (y, _, n) = old
    (X, _, M), (Y, _, L) = new
    delta = (X-x)-(Y-y)
    left, right = observed
    defect = P.kp*((left+right)-(x+X))/2 + P.ld*((right-left)-(X-x))
    excess = (error_energy(P, *new)-error_energy(P, *old)
              + (P.damping+P.ld)*delta**2 + storage(0, (M-L)-(m-n), P.a) + defect*delta)
    require(excess <= TOL, "BLOCKED_OBSERVER_LYAPUNOV")
    return excess, abs(defect)


def predict(P, inputs, prefix, corrupt=False):
    require(len(prefix) == N, "BLOCKED_VETA1_FUTURE_LEAK")
    state = (prefix[0], 0., np.zeros_like(P.r))
    # Shadow plant is only for auditing prefix work. It never supplies features.
    shadow = state
    output = [state[0]]
    maxima = np.full(4, -np.inf)
    for i in range(1, len(inputs)):
        u = P.gain*inputs[i-1] + P.bias
        obs = (prefix[i-1], prefix[i]) if i < N else None
        nxt, res, exc = advance(P, state, u, obs, corrupt)
        maxima[0:2] = np.maximum(maxima[0:2], (res, exc))
        if obs is not None:
            ref, r, e = advance(P, shadow, u)
            maxima[0:2] = np.maximum(maxima[0:2], (r, e))
            maxima[2:] = np.maximum(maxima[2:], lyapunov(P, (shadow, state), (ref, nxt), obs))
            shadow = ref
        state = nxt
        output.append(state[0])
    return np.asarray(output), dict(zip(("proximal_abs", "passivity_excess",
                                        "observer_excess", "measurement_defect"), map(float, maxima)))


def replay_stops(dx, radii):
    """Each row is a new bank state. A matrix of increments represents independent trials."""
    m = np.zeros(np.shape(dx)[1:] + (len(radii),))
    result = []
    for step in dx:
        m = np.clip(m+np.asarray(step)[..., None], -radii, radii)
        result.append(m)
    return np.array(result)


def m4_reversal_init(curves, radii, h):
    """curves[..., 0:3] are combined readings at τ−h, τ and τ+h."""
    raw = (2*curves[..., 1]-curves[..., 0]-curves[..., 2])/h
    require(raw.shape[-1] == len(radii), "BLOCKED_M4_SHAPE")
    return np.maximum(0., raw)


def projected_fit(X, target, initial):
    x = initial.copy()
    rate = .95/max(float(np.linalg.norm(X, 2)**2), 1e-20)
    for _ in range(STEPS):
        x = np.maximum(0., x-rate*(X.T @ (X @ x-target)))
    return x


def training_curves(pos, port, radii):
    """Matched monotone legs from opposite turning points, interpolation in travel / 2."""
    # Treat repeated encoder readings as pauses, not reversals.
    keep = np.r_[True, np.diff(pos) != 0.]
    pos, port = pos[keep], port[keep]
    sign = np.sign(np.diff(pos))
    turns = np.r_[0, 1+np.flatnonzero(sign[1:] != sign[:-1]), len(pos)-1]
    h = .45 * min(radii[0], np.min(np.diff(radii)))
    grid = radii[:, None] + h*np.array([-1., 0., 1.])
    legs = {-1: [], 1: []}
    for l, r in zip(turns[:-1], turns[1:]):
        distance = abs(pos[l:r+1]-pos[l])/2
        if distance[-1] >= grid.max():
            legs[int(sign[l])].append(np.interp(grid, distance, port[l:r+1]))
    counts = [len(legs[s]) for s in (-1, 1)]
    if not min(counts):
        # Never fabricate unobserved reversal data.
        return np.zeros_like(radii), counts
    y = (np.median(legs[1], axis=0)-np.median(legs[-1], axis=0))/2
    return m4_reversal_init(y, radii, h), counts


def fit_m3(u, x, seed, method):
    # Inverse mechanics on training only. Adding successive midpoint equations
    # eliminates the unmeasured initial velocity and its alternating mode.
    dx = np.diff(x)
    radii = np.ptp(x)*np.array([.01, .03, .07])
    require(radii[0] > 0, "BLOCKED_TRAINING_DOMAIN")
    m = replay_stops(dx, radii)
    X = m[1:]+m[:-1]
    L = np.column_stack((u[1:-1]+u[:-2], np.full(len(X), 2.), -dx[1:]-dx[:-1]))
    target = 2*np.diff(dx)
    # Common pilot for force conversion, damping and alternating velocity offset.
    pilot = lsq_linear(np.column_stack((L, -X)), target,
                       bounds=([0., -np.inf, 1e-5, 0., 0., 0.], np.inf), tol=1e-13)
    require(pilot.success, "BLOCKED_PILOT_FIT")
    gain, bias, damping = pilot.x[:3]
    inverse = gain*u[:-1]+bias-damping*dx
    residual = inverse-m @ pilot.x[3:]
    alt = (-1.)**np.arange(len(dx))
    # v_i = alt_i*v0 + offset_i from v_{i+1} = 2 dx_i - v_i.
    offset = np.r_[0., -2*alt[1:]*np.cumsum(alt*dx)[:-1]]
    v0 = np.mean(alt*(dx-offset-residual/2))
    port = inverse-2*(dx-offset-alt*v0)
    structured, counts = training_curves(x, np.r_[0., port], radii)
    rng = np.random.default_rng(seed)
    initial = structured if method == "M4" else rng.uniform(0., .7, len(radii))
    a = projected_fit(X, L @ pilot.x[:3]-target, initial)
    P = Plant(radii, a, damping, gain, bias)
    return P, dict(reversal_legs=counts, structured_available=bool(min(counts)),
                   init=initial.tolist(), weights=a.tolist(),
                   training_mse=float(np.mean((L @ pilot.x[:3]-X @ a-target)**2)),
                   r=radii.tolist(), gain=float(gain), bias=float(bias), damping=float(damping))


def dry_fixture():
    """synthetic_integrator_dry_run. Exact dry friction approximation and three PI channels."""
    P = Plant(np.array([.002, .04, .12, .28]), np.array([4., .31, .20, .14]), .36)
    n = 24841
    # Periodic triangle strokes. A small sinusoid keeps a constant
    # sign on each stroke. Inverse dynamics prescribes the input, then we
    # integrate it back independently through the implicit solver.
    j = np.arange(n)
    phase = (j % 160)/160
    desired = 2-8*abs(phase-.5) + .014*np.sin(2*np.pi*phase)
    d = np.diff(desired)
    v = 0.
    M = replay_stops(d, P.r)
    u = np.empty(n)
    for i, step in enumerate(d):
        u[i] = 2*(step-v)+P.damping*step+P.a @ M[i]
        v = 2*step-v
    u[-1] = 0.
    state = (desired[0], 0., np.zeros_like(P.r))
    shadow = (desired[0]+.3, .1, P.r.copy())
    y = [state[0]]
    maxima = np.full(3, -np.inf)
    for force in u[:-1]:
        nxt, res, exc = advance(P, state, force)
        measured = (state[0], nxt[0])
        obs, ro, eo = advance(P, shadow, force, measured)
        lyap, defect = lyapunov(P, (state, shadow), (nxt, obs), measured)
        require(defect == 0., "BLOCKED_OBSERVER_LYAPUNOV")
        maxima = np.maximum(maxima, (max(res, ro), max(exc, eo), lyap))
        state, shadow = nxt, obs
        y.append(state[0])
    require(np.max(abs(desired-y)) < 1e-8, "BLOCKED_FIXTURE_ROUNDTRIP")
    return u, np.asarray(y), maxima.tolist()

# Every family sees exactly one scalar displacement increment at each step.
# The two NARX state variables are its own predictions, never measured outputs.
WIDTH = 4
FAMILIES = ("LINEAR_SS", "R_leaky", "R_gru", "R_narx")


def rival_cost(name):
    # Width four. Charge 12 ops per scalar activation and two per dot-product term.
    k = WIDTH
    return {"LINEAR_SS": budget(3*k, 21*k+3),
            "R_leaky": budget(2*k, 19*k+3),
            "R_gru": budget(3*(k+2)*k+k, 6*(k+2)*k+46*k+3),
            "R_narx": budget(6*k, 24*k+3)}[name]


def recurrent(name, theta, dx, target=None):
    """Columns are independent episodes. Exact reverse-mode through the free rollout."""
    k = WIDTH
    core, out = theta[:-k], theta[-k:]
    D, dout = np.zeros_like(core), np.zeros_like(out)
    h = np.zeros((dx.shape[1], k))
    one = np.ones((len(h), 1))
    prev = np.zeros_like(one)
    y = np.zeros_like(dx)
    tape = []
    if name == "R_gru":
        U, R, G = core.reshape(3, k+2, k)
        dU, dR, dG = D.reshape(3, k+2, k)
    elif name == "LINEAR_SS":
        poles = np.tanh(core[:k])
    elif name == "R_narx":
        U, dU = core.reshape(5, k), D.reshape(5, k)
    for i in range(len(dx)):
        x = dx[i, :, None]
        old = h
        if name == "R_gru":
            joint = np.hstack((x, one, old))
            u, r = expit(joint @ U), expit(joint @ R)
            gated = np.hstack((x, one, r*old))
            cand = np.tanh(gated @ G)
            h = old + u*(cand-old)
            cache = (old, joint, u, r, gated, cand)
        elif name == "LINEAR_SS":
            h = poles*old + x*core[k:]
            cache = (old, x)
        elif name == "R_leaky":
            drive = np.tanh(x*core)
            h = .9*old + drive
            cache = (x, drive)
        elif name == "R_narx":
            joint = np.hstack((x, prev, y[i-1, :, None] if i else 0*one,
                               y[i-2, :, None] if i > 1 else 0*one, one))
            prev = x
            h = np.tanh(joint @ U)
            cache = (joint,)
        else:
            raise Blocked("BLOCKED_FAMILY")
        y[i] = h @ out
        if target is not None:
            tape.append((h, cache))
    if target is None:
        return y
    loss = np.mean((y-target)**2)
    dy = 2*(y-target)/target.size
    dh = np.zeros_like(h)
    for i in reversed(range(len(dx))):
        h, cache = tape[i]
        dout += h.T @ dy[i]
        dh += dy[i, :, None]*out
        if name == "R_gru":
            old, joint, u, r, gated, cand = cache
            dc = dh*u*(1-cand**2)
            du = dh*(cand-old)*u*(1-u)
            drh = dc @ G[2:].T
            dr = drh*old*r*(1-r)
            dG += gated.T @ dc
            dU += joint.T @ du
            dR += joint.T @ dr
            dh = dh*(1-u) + drh*r + du @ U[2:].T + dr @ R[2:].T
        elif name == "LINEAR_SS":
            old, x = cache
            D[:k] += (dh*old).sum(axis=0)*(1-poles**2)
            D[k:] += (dh*x).sum(axis=0)
            dh = dh*poles
        elif name == "R_leaky":
            x, drive = cache
            D += (dh*x*(1-drive**2)).sum(axis=0)
            dh = .9*dh
        else:
            (joint,) = cache
            du = dh*(1-h*h)
            dU += joint.T @ du
            if i:
                dy[i-1] += du @ U[2]
            if i > 1:
                dy[i-2] += du @ U[3]
            dh.fill(0.)
    return float(loss), np.r_[D, dout]


def fit_rival(name, dx, y, seed):
    cost = rival_cost(name)
    start = np.random.default_rng(seed).normal(0., .23, cost["params"])
    if name == "LINEAR_SS":
        start[:WIDTH] += 1.
    objective = lambda w: recurrent(name, w, dx, y)
    base = objective(start)[0]
    fit = minimize(objective, start, method="L-BFGS-B", jac=True,
                   bounds=[(-4., 4.)]*len(start), options={"maxiter": 60, "maxls": 30})
    require(np.isfinite(fit.fun) and fit.fun < base, "BLOCKED_TRAINING")
    return fit.x, dict(**cost, start=base, final=float(fit.fun), iterations=int(fit.nit),
                       status=int(fit.status))


def derivative_errors():
    rng = np.random.default_rng(271)
    dx, y = rng.normal(size=(2, 9, 3))
    errors = {}

    def compare(f, x):
        _, exact = f(x)
        h = 1e-6
        numeric = np.array([(f(x+h*e)[0]-f(x-h*e)[0])/(2*h) for e in np.eye(len(x))])
        return float(np.max(abs(exact-numeric)/(1+abs(numeric))))

    for family in FAMILIES:
        x = rng.normal(0., .2, rival_cost(family)["params"])
        errors[family] = compare(lambda w: recurrent(family, w, dx, y), x)

    def prox(a):
        r, m = np.array([.1, .5, .7]), np.array([.05, -.2, .4])
        d = pure_disp(r, a, m, 2.7, .8)
        den = 2.7 + a[abs(d+m) < r].sum()
        require(np.min(abs(abs(d+m)-r)) > .001, "BLOCKED_KINK")
        return d, -np.clip(m+d, -r, r)/den
    errors["M3_proximal"] = compare(prox, np.array([.3, .2, .1]))
    errors["M4_loss"] = compare(lambda a: (float(np.sum((dx @ a-y[:, 0])**2)),
                                             2*dx.T @ (dx @ a-y[:, 0])), np.ones(3))
    require(max(errors.values()) < 1e-5, "BLOCKED_ADJOINT")
    return errors
