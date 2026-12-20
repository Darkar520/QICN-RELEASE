"""Deterministic synthetic controls for the M2 obstructions and interventions.

external_support_certified=false, external_holdout_used=false, human_review_signed=false
"""
import json
import sys

BOUNDARY = dict(external_support_certified=False, external_holdout_used=False,
                human_review_signed=False)
try:
    import numpy as np
    from numpy.linalg import norm, pinv
    from scipy.optimize import brentq
    from scipy.spatial.distance import pdist
except ImportError:
    print(json.dumps(dict(verdict="BLOCKED_PYTHON_ENV", **BOUNDARY)))
    sys.exit(2)

import opcion1_models as models


def require(ok, label):
    if not ok:
        raise AssertionError(label)


def error(delta, limit, label):
    value = float(np.abs(delta).max())
    require(np.isfinite(value) and value <= limit, f"{label}: {value} > {limit}")
    return value


def jung(rng):
    z = np.array([[0., 0.], [2., 0.], [1., 1.5]])
    center, radius = np.array([1., 5/12]), 13/12
    require(max(pdist(z)) == 2 and radius > 1, "rational obstruction")
    error(norm(z - center, axis=1) - radius, 3e-16, "circumcenter")
    u = rng.normal(size=(512, 2))
    sq = ((u[:, None] - z)**2).sum(axis=2)
    residual = sq @ np.array([13, 13, 10])/36 - ((u - center)**2).sum(axis=1) - radius**2
    bary = error(residual, 9e-13, "barycentric identity")
    require(np.all(sq.max(axis=1) >= radius**2), "minimax")
    for d in (1, 2, 3, 5, 10):
        # Unit edge simplex in the zero-sum hyperplane of dimension d.
        vertices = (np.eye(d + 1) - 1/(d + 1))/np.sqrt(2)
        error(pdist(vertices) - 1, 1e-15, "diameter")
        error(vertices.mean(axis=0), 1e-15, "barycenter")
        error(norm(vertices, axis=1) - np.sqrt(d/(2*d + 2)), 1e-15, "Jung radius")
    line = np.array([-3., -1., 0., 4.])
    mid = (line.min() + line.max())/2
    require(max(abs(line - mid)) == np.ptp(line)/2 == 3.5, "scalar midpoint")
    return dict(radius=radius, max_barycentric_error=bary)


def polygon(n):
    phase = np.arange(n)*2*np.pi/n
    return np.array([np.cos(phase), np.sin(phase)])


def probes(rng):
    a = rng.uniform(.1, 1., 8)
    m = rng.uniform(.2, 1., 8)
    vmax = .5*a @ m**2
    states = np.array([m, -m, 0*m])
    targets = .5*(states**2) @ a
    for _ in range(128):
        pred = states @ rng.normal(size=8) + rng.normal()
        require(max(abs(targets - pred)) >= vmax/2, "white-box convex hull")
    error(max(abs(targets - vmax/2)) - vmax/2, 1e-15, "optimal constant")
    tight = np.vstack((polygon(8), np.ones(8)/np.sqrt(2)))
    frames = dict(Mercedes=polygon(3), Pentagon=polygon(5), Tight=tight,
                  Generic=rng.normal(size=(4, 9)))
    signed, positive = {}, {}
    for name, A in frames.items():
        k, n = A.shape
        X = np.hstack((np.eye(n), -np.eye(n)))
        Z = A @ X
        floor = 1 - k/n
        loss = norm(X - pinv(A) @ Z, axis=0)
        error(np.mean(loss**2) - floor, 1e-14, name)
        require(max(loss) >= np.sqrt(floor) - 1e-14, "worst case")
        if name != "Generic":
            error(loss - np.sqrt(floor), 1e-14, "equal norm tight frame")
        for _ in range(32):
            P, bias = rng.normal(size=(n, k)), rng.normal(size=(n, 1))
            e = norm(X - (P @ Z + bias), axis=0)
            require(np.mean(e**2) >= floor and max(e) >= np.sqrt(floor), "signed")
        signed[name] = float(np.mean(loss**2))
        if name in ("Mercedes", "Pentagon"):
            affine = np.vstack((A, np.ones(n)))
            positive[name] = float(norm(np.eye(n) - pinv(affine) @ affine)**2/n)
    require(positive["Mercedes"] < 1e-28, "positive dictionary exact reconstruction")
    error(positive["Pentagon"] - .4, 1e-15, "positive dictionary floor")
    A = np.array([[1, 0, 1], [0, 1, 1]])
    X = np.vstack((np.eye(3), -np.eye(3)))
    lookup = {tuple(A @ x): x for x in X}
    require(len(lookup) == 6 and all(np.array_equal(lookup[tuple(A @ x)], x) for x in X),
            "signed nonlinear decoder")
    delta = 2.**-np.arange(1, 21)
    # The targets 0 and 1 tolerate 1/8 error at both ends of a shrinking interval.
    slopes = (.875 - .125)/delta
    error(.125 + slopes*delta - .875, 0, "sharp Lipschitz cost")
    smaller = slopes*.99
    intercept = .5*(1-smaller*delta)
    require(np.all(intercept > .125) and np.all(1-intercept-smaller*delta > .125),
            "even the minimax bias misses the target below the critical slope")
    require(np.all(np.diff(slopes) > 0) and slopes[-1] > 1e5, "blowup")
    return dict(signed_mse=signed, positive_mse=positive, last_slope=slopes[-1])


def closed_loop(force, pair, stiffness, damping, weight):
    """Scalar midpoint solve with two unit stops. Output columns are x, v, port and memories."""
    x = v = 0.
    mass = .5
    gain = 2*mass + damping + stiffness/2
    m, n = pair
    out = np.empty((len(force), 5))
    saturations = 0

    def clip(z):
        return min(1., max(-1., z))

    for t, f in enumerate(force):
        b = f + 2*mass*v - stiffness*x

        def residual(d):
            return gain*d + weight*(clip(m + d) + clip(n + d)) - b

        span = (abs(b) + 2*weight + 1)/gain
        d = brentq(residual, -span, span, xtol=1e-15)
        require(abs(residual(d)) < 2e-13, "implicit step residual")
        saturations += int(max(abs(m+d), abs(n+d)) >= 1)
        m, n = clip(m+d), clip(n+d)
        x, v = x+d, 2*d-v
        out[t] = x, v, weight*(m+n), m, n
    return out, saturations


def ports(d, a):
    return np.clip(np.asarray(d)[..., None] + np.array([a, -a]), -1., 1.)


def automorphism(rng):
    force = rng.normal(size=256)*8
    y, hits = closed_loop(force, (.5, -.5), .5, 1., 1.)
    z, _ = closed_loop(force, (-.5, .5), .5, 1., 1.)
    require(hits > 10, "plastic steps")
    diff = error(y[:, :3] - z[:, :3], 0., "identical observables")
    error(y[:, 3:] - z[:, 4:2:-1], 0., "permuted memory")
    d = np.linspace(-.6, .6, 601)
    error(ports(d, .4).sum(axis=1) - 2*d, 1e-15, "slack")
    eps = np.linspace(.001, .4, 400)
    gap = (ports(.6 + eps, 0) - ports(.6 + eps, .4)).sum(axis=1)
    error(gap - eps, 1e-15, "sharp slack loss")
    return dict(max_io_diff=diff, saturated_steps=hits, slack=.6)


def gauge(rng):
    C, a, r = rng.uniform(-.5, .5, (6, 3)), rng.uniform(.1, .8, 6), rng.uniform(.2, .8, 6)
    U, _ = np.linalg.qr(rng.normal(size=(3, 3)))
    order = rng.permutation(6)
    lam = np.array([-.5, .75, -2., 1., -1., 1.5])
    B = lam[:, None]*(C[order] @ U.T)
    b, s = a[order]/lam**2, abs(lam)*r[order]
    m = rng.uniform(-1., 1., 6)*r
    n = lam*m[order]
    split = np.array([0, 0, 1, 2, 3, 4, 5])
    weights = a[split].copy()
    weights[:2] *= [.3, .7]
    p = m[split]

    def evolve(C, a, r, m, d):
        z = m + C @ d
        h = np.clip(z, -r, r)
        q = C.T @ (a*h)
        return h, np.r_[q, .5*a @ h**2, (a*r) @ abs(z-h)]

    worst = 0.
    for d in rng.normal(size=(64, 3)):
        m, obs = evolve(C, a, r, m, d)
        n, rot = evolve(B, b, s, n, U @ d)
        p, twin = evolve(C[split], weights, r[split], p, d)
        rot[:3] = U.T @ rot[:3]
        worst = max(worst, error(rot-obs, 1e-14, "signed gauge"),
                    error(twin-obs, 1e-14, "split"), error(p-m[split], 1e-14, "copies"),
                    error(n-lam*m[order], 1e-14, "memory"))
    square, hexagon = np.eye(2), polygon(3).T
    error(hexagon.T @ hexagon - 1.5*square, 1e-15, "Gram")
    X = rng.uniform(-.5, .5, (128, 2))
    X = np.vstack((X, [2., 0.]))
    q = 1.5*np.clip(X @ square.T, -1., 1.) @ square
    z = np.clip(X @ hexagon.T, -1., 1.) @ hexagon
    error(q[:-1]-z[:-1], 1e-15, "elastic")
    error([q[-1, 0]-1.5, z[-1, 0]-2], 1e-15, "plastic divergence")
    thresholds = np.arange(1, 17)/16
    design = np.minimum.outer(thresholds, thresholds)
    truth = rng.uniform(.1, 2., len(thresholds))
    weights = np.linalg.solve(design, design @ truth)
    recovery = error(weights-truth, 1e-9, "distinct 1D thresholds")
    return dict(max_gauge_split_error=worst, prandtl_ishlinskii_error=recovery)


def budgets(rng):
    rho, gamma, kappa = .6, 1.25, 2.
    results = {}
    for T in (50, 200, 1000):
        def compare(force, K, weight, quiet):
            y, h1 = closed_loop(force, (.4, -.4), K, gamma, weight)
            z, h2 = closed_loop(force, (0., 0.), K, gamma, weight)
            displacement = max(abs(y[:, 0]))
            if quiet:
                require(h1 + h2 == 0 and displacement <= rho, "silent tube")
                error(y[:, :3] - z[:, :3], 1e-12, "observable trajectory")
                error(y[:, 3:] - z[:, 3:] - [.4, -.4], 1e-12, "fixed separation")
            else:
                require(h1 > 0 and displacement > rho, "unscaled drift")
                require(max(abs(y[:, 2] - z[:, 2])) > 1e-8, "port separates")
            return displacement, h1 + h2

        f = rng.normal(size=T)
        full = np.sqrt(2*kappa*gamma)*rho
        f *= full/norm(f)
        error(norm(f)-full, 1e-14, "complete stiff budget")
        stiff, hits = compare(f, kappa, .5, True)
        # Weak positive springs allow drift over each finite horizon.
        unscaled = np.full(T, gamma*rho/np.sqrt(T))
        scaled = unscaled/np.sqrt(T)
        error(np.sqrt(T)*norm(scaled)-gamma*rho, 1e-14, "integrator budget")
        drift, _ = compare(unscaled, 0., 1e-4, False)
        safe, scaled_hits = compare(scaled, 0., 1e-4, True)
        require(drift > .8*rho*np.sqrt(T), "square root horizon cost")
        results[T] = dict(stiff=stiff, stiff_saturations=hits, unscaled=drift,
                          scaled=safe, scaled_saturations=scaled_hits)
    return results


def interventions(rng):
    d = rng.uniform(-.5, .5, 512)
    p, q = ports(d, .5), ports(d, 0.)
    before = error((p-q).sum(axis=1), 9e-16, "passive observations")
    after = float(min(abs(p[:, 1] - q[:, 1])))
    require(after > .2, "ablation reveals memory")
    error(q[:, 1]-p[:, 1]-.5, 1e-15, "lesion gap")
    x0 = .75

    def rollout(z):
        x = y = z
        gaps = []
        for t in range(48):
            x = x/2 - x/4
            y = y/2 - x0/4**(t+1)
            gaps.append(abs(x-y))
        return gaps

    nominal, perturbed = max(rollout(x0)), rollout(x0+1)[0]
    require(nominal == 0. and perturbed == .25, "feedback boundary")
    return dict(before=before, after=after, nominal=nominal, perturbed=perturbed)


def homotopy(rng):
    tau, r = models.SMOOTH, models.RADIUS

    def softclip(z):
        return tau*(np.logaddexp(0, (z+r)/tau) - np.logaddexp(0, (z-r)/tau)) - r

    grid = np.linspace(-3*r, 3*r, 12001)
    gap = abs(softclip(grid) - np.clip(grid, -r, r))
    peak = float(max(gap))
    # At finite r the exact peak differs from the upper bound by a tail term.
    exact = tau*(np.log(2)-np.log1p(np.exp(-2*r/tau)))
    error(peak-exact, 1e-15, "softclip peak")
    error(abs(grid[np.argmax(gap)])-r, 1e-15, "peak location")
    require(peak <= tau*np.log(2)+1e-15, "uniform softclip bound")

    name = "R_gated_homotopy"
    w = np.array([6., 7., .04, .5, .1, -.1, .3, .4, .2])
    meta = models.gated_metadata(name, w)
    alpha = meta[0]
    smooth = hard = last = np.zeros((32, 2))
    bound = worst = 0.
    for t in range(1, 81):
        x, y, drive = rng.uniform(-.15, .15, (3, *last.shape))
        prev = smooth
        smooth, tape = models.update(name, w, x, prev, last, y, drive, meta)
        hard = np.clip(hard + y - last, -r, r)
        p = r*tape[2][:, None]
        error(smooth - softclip(alpha*prev + y - last + p), 1e-15, "gated update")
        bound = max(bound, float(np.max(abs(p))))
        worst = max(worst, error(smooth-hard, t*((1-min(alpha))*r + bound + tau*np.log(2)),
                                 "homotopy trajectory"))
        require(np.max(abs(smooth)) <= r+1e-15, "invariant interval")
        last = y

    n = rng.integers(2, 10000, 1000)
    k, width, var = rng.uniform(.01, 8., (3, 1000))
    var[::10] = 0.
    penalty = 7*width*k/(3*(n-1))
    radius = np.sqrt(2*var*k/n) + penalty
    g = radius*(1 + rng.uniform(.00001, .1, 1000))
    require(np.all(g > radius) and np.all(radius >= penalty), "strict EB margin")
    lower = 7*width*k/(3*g)
    require(np.all(1+lower < n) and np.all(2*var*k/g**2 + lower < n), "EB wall")
    wall = 7*2*np.log(1920)/(3*(768-1))
    require(f"{wall:.5f}" == "0.04600", "Camino 2")
    return dict(peak=peak, max_tracking_error=worst, eb_cases=len(n), camino2_floor=wall)


def statistical(rng):
    y = rng.integers(0, 8, 512)
    w = rng.uniform(size=len(y))
    w[y == 7] = 0.
    w /= w.sum()
    f = rng.normal(size=(len(y), 6))
    g = rng.normal(size=(9, 6))
    mass = np.bincount(y, w, minlength=len(g))
    mean = np.zeros_like(g)
    np.add.at(mean, y, w[:, None]*f)
    np.divide(mean, mass[:, None], out=mean, where=mass[:, None] > 0)
    require(np.all(mean[7:] == 0), "zero-mass and empty fibers")

    def risk(z):
        return w @ (z**2).sum(axis=1)

    residual = risk(f-g[y]) - risk(f-mean[y]) - risk(mean[y]-g[y])
    pyth = error(residual, 9e-14, "Hilbert Pythagoras")
    q = rng.uniform(size=len(mass))
    q[0] = .5
    floor = mass @ np.minimum(q, 1-q)
    classifiers = (np.arange(2**len(q))[:, None] >> np.arange(len(q))) & 1
    risks = np.where(classifiers, 1-q, q) @ mass
    error(min(risks)-floor, 1e-15, "binary Bayes floor")
    error(np.where(q >= .5, 1-q, q) @ mass - floor, 1e-15, "threshold attains")

    for bits in range(1, 7):
        m = 2**bits
        grid = np.arange(m+1)/m
        lower = 2.**(-bits-1)
        for _ in range(64):
            code = rng.integers(0, m, len(grid))
            lo, hi = np.ones(m), np.zeros(m)
            np.minimum.at(lo, code, grid)
            np.maximum.at(hi, code, grid)
            require(max(hi-lo)/2 >= lower, "best center after compression")
        dense = np.linspace(0., 1., 128*m+1)
        bins = np.minimum((m*dense).astype(int), m-1)
        require(max(abs(dense - (bins+.5)/m)) == lower, "optimal truncation")
        digits = (np.arange(m)[:, None] >> np.arange(bits)) & 1
        # Integer endpoints avoid rounding at the exact one-unit separation.
        left = np.sort((2*digits) @ (3**np.arange(bits)))
        gaps = np.diff(left)-1
        require(min(gaps)/3**bits >= 3.**(-bits), "Cantor cylinder separation")
    return dict(pythagorean_error=pyth, binary_floor=floor, max_bits=bits)


def main():
    families = [jung, probes, automorphism, gauge, budgets, interventions, homotopy, statistical]
    results = {f"CE-M2-{j}": check(np.random.default_rng(2300+j))
               for j, check in enumerate(families, 1)}
    print(json.dumps(dict(verdict="M2_INTERPRETABILITY_PASS", results=results, **BOUNDARY),
                     allow_nan=False))


if __name__ == "__main__":
    main()
