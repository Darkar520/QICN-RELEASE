"""Synthetic M1 checks. No inputs, model fitting, or external evaluation."""
import json
import sys

BOUNDARY = dict(external_support_certified=False, external_holdout_used=False,
                human_review_signed=False)
try:
    import numpy as np
    from numpy.linalg import norm, solve
except ImportError:
    print(json.dumps(dict(verdict="BLOCKED_PYTHON_ENV", **BOUNDARY)))
    sys.exit(2)


def require(test, label):
    if not test:
        raise AssertionError(label)


def check_error(value, limit, label):
    error = float(np.max(np.abs(value)))
    require(np.isfinite(error) and error <= limit, f"{label}: {error} > {limit}")
    return error


def port(C, a, m):
    return C.T @ (a * m)


def clips(z, r):
    return np.clip(z, -r, r)


def ball(z, r):
    return z / np.maximum(1., norm(z, axis=-1) / r)[..., None]


def objective(A, b, C, a, r, m, d):
    z = m + C @ d
    s = clips(z, r)
    return .5 * (d @ A @ d) - b @ d + a @ (s * (z - .5 * s))


def residual(A, b, C, a, r, m, d):
    return A @ d + port(C, a, clips(m + C @ d, r)) - b


def pdas(A, b, C, a, r, m, guarded=True):
    """Newton on the free rows. Plain PDAS revisiting a partition repeats its solve."""
    elastic = A + C.T @ (a[:, None] * C)
    d = solve(elastic if guarded else A, b - port(C, a, m))
    seen = set()
    backtracks = 0
    contracted = 0
    for iteration in range(64):
        g = residual(A, b, C, a, r, m, d)
        err = norm(g)
        if err <= 1e-12:
            return d, iteration, backtracks, contracted
        z = m + C @ d
        status = np.where(z > r, 1, np.where(z < -r, -1, 0))
        key = tuple(status)
        if not guarded and key in seen:
            return None
        seen.add(key)
        free = status == 0
        J = A + C[free].T @ (a[free, None] * C[free])
        offset = np.where(free, m, status * r)
        trial = solve(J, b - port(C, a, offset))
        if not guarded:
            d = trial
            continue
        cost = objective(A, b, C, a, r, m, d)
        slack = 1e-13 * (1 + abs(cost))
        direction = trial - d
        slope = g @ direction
        require(slope < 0, "descent")
        if (norm(residual(A, b, C, a, r, m, trial)) <= .5 * err
                and objective(A, b, C, a, r, m, trial) <= cost + slack):
            d = trial
            contracted += 1
            continue
        for power in range(40):
            step = .5 ** power
            trial = d + step * direction
            if objective(A, b, C, a, r, m, trial) <= cost + 1e-4 * step * slope + slack:
                d = trial
                backtracks += power
                break
        else:
            raise AssertionError("Armijo failed")
    raise AssertionError("PDAS iteration limit")


def stress():
    A = np.diag([1., 20., 400.])
    require(np.linalg.cond(A) == 400., "condition number")
    rng = np.random.default_rng(1702)
    cycles = backtracks = contracted = iterations = 0
    worst = 0.
    cases = 128
    for _ in range(cases):
        C = rng.normal(size=(12, 3)) * 2
        a = rng.uniform(3., 10., 12)
        r = rng.uniform(.2, 1., 12)
        m = rng.uniform(-1., 1., 12) * r
        b = rng.normal(size=3) * 40
        args = A, b, C, a, r, m
        plain = pdas(*args, guarded=False)
        cycles += int(plain is None)
        d, count, reductions, fast = pdas(*args)
        iterations = max(iterations, count)
        backtracks += reductions
        contracted += fast
        worst = max(worst, check_error(norm(residual(*args, d)), 1e-12, "PDAS"))
        if plain is not None:
            check_error(plain[0] - d, 2e-12, "unique solution")
    require(cycles > 0 and backtracks > 0 and contracted > 0, "untested PDAS branches")
    return dict(seed=1702, k=3, N=12, kappa=400, cases=cases, plain_cycles=cycles,
                guarded_passes=cases, max_iterations=iterations, max_residual=worst,
                backtracks=backtracks, contractive_steps=contracted, relative_slack=1e-13)


def projection_checks(rng):
    max_box = max_ball = 0.
    for k in (1, 2, 3, 7):
        for _ in range(24):
            C = rng.normal(size=(8, k)) / np.sqrt(k)
            a = rng.uniform(0., 1., 8)
            r = rng.uniform(.1, 1., 8)
            m = r * rng.uniform(-1., 1., 8)
            d, e = rng.normal(size=(2, k))
            z = m + C @ d
            s = clips(z, r)
            supply = port(C, a, s) @ d
            loss = a @ (.5 * (s*s - m*m + (s-m)**2) + r * abs(z-s))
            max_box = max(max_box, check_error(supply - loss, 1e-13, "box dissipation"))
            n = r * rng.uniform(-1., 1., 8)
            t = clips(n + C @ e, r)
            inc = port(C, a, s-t) @ (d-e) - .5 * (a @ ((s-t)**2 - (m-n)**2))
            inc -= .5 * (a @ ((s-t) - (m-n))**2)
            require(inc >= -1e-13, "incremental bank")
            # A box vertex exposes the supporting hyperplane in direction e.
            corner = r * np.sign(C @ e)
            f = port(C, a, corner)
            support = (a*r) @ abs(C @ e)
            check_error(f @ e - support, 1e-13, "support attained")
            require(supply - (a*r) @ abs(C @ d) <= 1e-13, "support upper bound")
            check_error(port(C, a, clips(corner, r)) - f, 1e-13, "stiction")

            m, n = (ball(u, r) for u in rng.normal(size=(2, 8, k)))
            z = m + d
            s, t = ball(z, r), ball(n + e, r)
            require(np.all(norm(s, axis=1) <= r + 1e-14), "ball feasibility")
            require(np.all(norm(s-t, axis=1) <= norm(z-n-e, axis=1) + 1e-14), "nonexpansion")
            energy = lambda u: .5 * (a @ np.sum(u*u, axis=1))
            loss = energy(s) - energy(m) + energy(s-m) + (a*r) @ norm(z-s, axis=1)
            max_ball = max(max_ball, check_error((a @ s) @ d - loss, 1e-13, "ball dissipation"))
            inc = (a @ (s-t)) @ (d-e) - (energy(s-t) - energy(m-n))
            inc -= energy((s-t) - (m-n))
            require(inc >= -1e-13, "incremental ball bank")
    return dict(coupled=max_box, isotropic=max_ball)


def static_checks(rng):
    A = np.array([[2., .1, .2], [.1, 1., -.1], [.2, -.1, 1.5]])
    mu = np.linalg.eigvalsh(A)[0]
    skew = A + np.array([[0., .3, .7], [-.3, 0., .1], [-.7, -.1, 0.]])
    gaps = []
    errors = []
    free_count = set()
    for _ in range(48):
        a = rng.uniform(.1, .6, 8)
        C = rng.normal(size=(8, 3)) / 2
        r = rng.uniform(.25, 1., 8)
        m, n = rng.uniform(-1., 1., (2, 8)) * r
        b, b2 = rng.normal(size=(2, 3))
        args = A, b, C, a, r, m
        d = pdas(*args)[0]
        z = m + C @ d
        s = clips(z, r)
        y = b - port(C, a, s)
        dual = a @ (s * (m - .5*s)) - .5 * y @ solve(A, y)
        gaps.append(check_error(objective(*args, d) - dual, 1e-12, "Huber dual gap"))
        e = pdas(A, b2, C, a, r, n)[0]
        bound = (norm(b-b2) + (a * norm(C, axis=1)) @ abs(m-n)) / mu
        require(norm(d-e) <= bound + 1e-13, "joint stability")
        require(objective(*args, e) >= dual + .5 * mu * norm(e-d)**2 - 1e-13, "growth")
        # The skew part changes the Lipschitz bound but vanishes in the quadratic form.
        for op in (A, skew):
            L = norm(op, 2) + a @ np.sum(C*C, axis=1)
            eta = mu / L**2
            rate = np.sqrt(1 - 2*eta*mu + eta**2 * L**2)
            step = lambda u: u - eta * residual(op, b, C, a, r, m, u)
            require(rate < 1 and norm(step(d)-step(e)) <= rate * norm(d-e) + 1e-13,
                    "Banach contraction")
        # C perturbs both the sensing map and the transposed effort map.
        free = abs(z) < r
        free_count.add(int(sum(free)))
        J = A + C[free].T @ (a[free, None] * C[free])
        db = rng.normal(size=3)
        dm, da, dr = rng.normal(size=(3, 8))
        dC = rng.normal(size=C.shape)
        ds = np.where(free, dm + dC @ d, np.sign(z)*dr)
        tangent = solve(J, db - port(dC, a, s) - port(C, a, ds) - port(C, da, s))

        def shifted(h):
            Ch, rh, mh = C + h*dC, r + h*dr, m + h*dm
            u = pdas(A, b+h*db, Ch, a+h*da, rh, mh)[0]
            zh = mh + Ch @ u
            require(np.all(np.where(free, abs(zh) < rh, np.sign(z)*zh > rh)), "face changed")
            return u

        # Bound the perturbation of C by the central-difference scale in float64.
        h = np.cbrt(np.finfo(float).eps) / max(1., norm(dC))
        errors.append(check_error((shifted(h)-shifted(-h))/(2*h) - tangent, 1e-9, "tangent"))
    require(len(free_count) > 1, "face coverage")
    return dict(cases=len(gaps), max_gap=max(gaps), max_sensitivity_error=max(errors),
                nonsymmetric_contraction=True)


def dynamics(k, rng):
    # Unit step, K = 0. Eliminating v_next gives A = 2 M + D.
    M = np.diag(np.linspace(1., 1.4, k))
    C = np.vstack((np.eye(k), np.linspace(-.5, .5, k)))
    a = np.linspace(1., 1.4, k+1)
    r = np.full(k+1, .8)
    require(np.linalg.eigvalsh(C.T @ (a[:, None] * C))[0] > .9, "Gram rank")
    worst = 0.
    for damping in (.4, 0.):
        D = damping * np.eye(k)
        A = 2*M + D
        m = np.linspace(-.6, .6, k+1)
        x, v = rng.normal(size=(2, k))
        energy = lambda v, m: .5 * (v @ M @ v + a @ (m*m))
        initial = energy(v, m)
        forces = rng.normal(size=(256, k)) if damping else np.zeros((256, k))
        increments = []
        tv = np.zeros(k+1)
        for t, f in enumerate(forces):
            d = pdas(A, 2*M @ v + f, C, a, r, m)[0]
            V = 2*d - v
            s = clips(m + C @ d, r)
            q = port(C, a, s)
            check_error(M @ (V-v) + D @ d + q - f, 1e-12, "momentum")
            loss = abs(m + C @ d - s)
            tv += loss
            balance = (energy(V, s) - energy(v, m) - f @ d + d @ D @ d
                       + .5 * a @ ((s-m)**2) + (a*r) @ loss)
            worst = max(worst, check_error(balance, 1e-13, "energy balance"))
            increments.append(d)
            if t:
                rhs = (2*M-D) @ old_d + A @ d + forces[t-1] - f + q - old_q
                check_error(4*M @ v - rhs, 1e-12, "anti-Nyquist")
            old_d, old_q = d, q
            x, v, m = x+d, V, s
            if t == 191:
                x_tail, m_tail = x.copy(), m.copy()
        if damping:
            require(norm(increments) <= norm(forces)/damping + np.sqrt(initial/damping), "gain")
        else:
            require(np.all(tv*a*r <= initial + 1e-13), "play variation")
            tail = max(norm(v), norm(q), norm(x-x_tail), norm(m-m_tail))
            check_error(tail, 1e-11, "unforced tail")
    return dict(k=k, max_balance_error=worst, undamped_tail=float(tail))


def counterexamples():
    I = np.eye(2)
    C = np.array([[1., -1.]])
    b = np.array([1.5, -.2])
    args = I, b, C, np.array([10.]), np.ones(1), np.zeros(1)
    d = pdas(*args)[0]
    check_error(d - [29/42, 64/105], 1e-14, "CE-M1-1")
    T = I + 10 * C.T @ C
    diagonal = b / np.diag(T)
    gs = solve(np.tril(T), b)
    require(d[1] > 0 > b[1] and norm(residual(*args, diagonal)) > .1
            and norm(residual(*args, gs)) > .1, "decoupling / one GS sweep / sign")

    # Distinct sensing and effort axes, M = D = I and f = 0.
    c, effort = I
    v = np.array([np.sqrt(2519), -51.]) / 32
    dx = solve(3*I, 2*v - 4*effort)
    s = clips(c @ dx, 1.)
    V = 2*dx - v
    check_error(V-v + dx + 4*s*effort, 1e-14, "CE-M1-2 force")
    energies = [.5 * (v @ v), .5 * (V @ V + 4*s*s)]
    check_error(np.array(energies) - [5/2, 29/4], 1e-14, "CE-M1-2 growth")

    C = c[None, :]
    for t in (-2., 0., 2.):
        for A, weight, direction in ((np.zeros_like(I), 1., effort),
                                     (np.diag([-1., 1.]), 2., c), (I, -2., c)):
            check_error(residual(A, np.zeros(2), C, np.array([weight]), np.ones(1),
                                 np.zeros(1), t*direction), 0., "CE-M1-3 roots")
    for k in (1, 2, 3, 8, 64, 256):
        z = np.ones(k)
        ratio = norm(clips(z, 1.)) / norm(ball(z, 1.))
        check_error(ratio - np.sqrt(k), 1e-14, "CE-M1-4 anisotropy")
    regimes = []
    for beta, gamma, sign in ((800., -1100., -1), (-.3, 1., 1)):
        A = 2.
        for u in (-1., 1.):
            z = 1.
            den = A - gamma*abs(z)
            rate = den*u - beta*abs(u)*z
            quad = z*u - z/A*rate
            other = z*u - z/den*rate
            check_error(quad - (gamma*abs(z)*z*u + beta*abs(u)*z*z)/A, 1e-13, "quadratic")
            check_error(other - beta*abs(u)*z*z/den, 1e-13, "nonquadratic")
        require(den > 0 and sign*(beta+gamma) > 0 and sign*quad > 0 > sign*other,
                "Bouc-Wen regime at u = z = 1")
        regimes.append(dict(beta=beta, gamma=gamma, quadratic=quad, nonquadratic=other))

    rows = np.array([[1., 1.], [0., 1.]])
    mode = np.array([.6, .8])
    gain = np.array([.5, 1.]) @ ((rows @ mode)**2)
    lower = lambda rho: (1 + rho**2) / (8 * (1 - rho**2))
    require(4*lower(.1)*gain < 1 and gain < 4*(1-.1) and 2*lower(.9999)*gain > 1000,
            "CE-M1-5 authority separation")
    t = np.arange(1025.)
    x = t[:, None] * effort
    require(np.linalg.matrix_rank(C) == 1 and norm(x[-1]) == 1024., "CE-M1-T6 rank")
    check_error(np.diff(x, axis=0) - effort, 0., "drift velocity")
    check_error(x @ C.T, 0., "invisible displacement")
    check_error(residual(2*I, 2*effort, C, np.ones(1), np.ones(1), np.zeros(1), effort),
                0., "unforced drift equation")
    return dict(displacement=d.tolist(), energies=energies, regimes=regimes,
                modal_gain=float(gain), drift=float(norm(x[-1])))


def main():
    np.seterr(invalid="raise", divide="raise", over="raise")
    rng = np.random.default_rng(2701)
    require(rng.normal(size=0).dtype == np.float64, "float64 required")
    result = dict(verdict="M1_MULTIVARIABLE_PASS", seed=2701, **BOUNDARY,
                  dissipation=projection_checks(rng), static=static_checks(rng),
                  trajectories=[dynamics(k, rng) for k in (2, 3)],
                  counterexamples=counterexamples(), pdas=stress())
    print(json.dumps(result, allow_nan=False, sort_keys=True))


if __name__ == "__main__":
    main()
