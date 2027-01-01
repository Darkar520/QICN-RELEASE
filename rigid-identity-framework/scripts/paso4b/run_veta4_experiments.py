"""BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false"""
import os
import sys

if sys.flags.no_site:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)

import argparse
from fractions import Fraction
import json
from math import isqrt

for backend in ("OPENBLAS", "MKL", "OMP", "BLIS"):
    os.environ[backend + "_NUM_THREADS"] = "1"
try:
    import numpy as np
except ImportError:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)

SEEDS = (11, 29, 47)
TOL = 1e-10
B = 1 / 64
BOUNDARY = dict(policy=__doc__, external_support_certified=False, external_holdout_used=False,
                human_review_signed=False)


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def project(p, length):
    centre = np.zeros_like(p)
    centre[:, 0] = np.clip(p[:, 0], -length, length)
    v = p - centre
    return centre + v / np.maximum(1., np.linalg.norm(v, axis=1, keepdims=True))


def diameter(p):
    # Distances to the bounding-box centre prune pairs by the triangle inequality.
    span = np.ptp(p, axis=0)
    if span.max() == 0:
        return 0.
    radii = np.linalg.norm(p - (p.min(axis=0) + span/2), axis=1)
    lower = np.linalg.norm(p - p[radii.argmax()], axis=1).max()
    p = np.unique(p[radii + radii.max() >= lower - 1e-14], axis=0)
    return float(np.sqrt(max(((q[:, None, 0] - p[:, 0]) ** 2 +
                              (q[:, None, 1] - p[:, 1]) ** 2).max()
                             for q in np.array_split(p, (len(p) + 127) // 128))))


def stadium(denom):
    length = Fraction(1, denom)
    d = 2 * length + 2 + isqrt(denom)
    # At the right cap, X >= d-2L-1, |Y| <= 1. Thus
    # 1-X/sqrt(X²+Y²) <= 1/X². After step two x lies in [L-loss,L].
    loss = 1 / (d - 2 * length - 1) ** 2
    require(loss < length and 2 * length - loss > 0, "cap certificate")
    L = float(length)
    grid = np.linspace(-1., 1., 65)
    box = np.array(np.meshgrid(L * grid, grid)).reshape(2, -1).T
    angles = np.linspace(-np.pi / 2, np.pi / 2, 129)
    cap = (np.linspace(0., 1., 33)[1:, None, None] *
           np.stack((np.cos(angles), np.sin(angles)), axis=1)).reshape(-1, 2) + [L, 0]
    p = np.vstack((box, cap, -cap))
    impulses = [[float(d), 0], [-1, 2], [2 * L + 1, -1]]
    arc = project(p + impulses[0], L)
    flat = project(arc + impulses[1], L)
    tip = project(flat + impulses[2], L)
    require(np.min(arc[:, 0]) > 1 and np.ptp(arc[:, 0]) <= float(loss) + TOL and
            np.max(np.abs(flat[:, 1] - 1)) < TOL and
            np.max(np.abs(tip - [L + 1, 0])) < TOL, "protocol")
    candidates = impulses + [[0., 0.]] + [
        [a * x, a * y] for a in (2., float(d))
        for x, y in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1))]
    ranking = []
    for u in candidates:
        first = project(p + u, L)
        for v in candidates:
            last = project(first + v, L)
            ranking.append((np.ptp(last, axis=0).max(), u, v))
    best, pair = np.inf, None
    for lower, u, v in sorted(ranking):
        if lower >= best:
            break  # coordinate span bounds Euclidean diameter from below
        score = diameter(project(project(p + u, L) + v, L))
        if score < best:
            best, pair = score, [u, v]
    return dict(L=L, points=len(p), impulses=impulses, scaled=(float(d)-2*L-2)*np.sqrt(L),
                width=float(np.ptp(arc[:, 0])), rational_upper=str(loss), certified_d3=0,
                d3=diameter(tip), d2=best, best_pair=pair, trials=len(candidates)**2)


def adam(x, y, rng, head="linear", steps=260):
    """Full batch squared error. The sparse heads train through their continuous output."""
    dim = {"linear": y.shape[1], "relu": 1, "top1": 2}[head]
    params = [rng.normal(0, .55, (x.shape[1], 24)), rng.normal(.1, .15, 24),
              rng.normal(0, .12, (24, dim)), np.full(dim, .6 if head == "top1" else 0.)]
    mean = [np.zeros_like(p) for p in params]
    var = [np.zeros_like(p) for p in params]
    w, a, v, c = params

    def forward(data):
        h = np.maximum(0, data @ w + a)
        raw = h @ v + c
        if head == "linear":
            return h, raw, raw, raw
        # Top-1 keeps only the winner's excess over the runner-up, zero at a tie.
        gap = raw if head == "relu" else np.maximum(0, raw) @ np.array([[1.], [-1.]])
        z = np.maximum(0, np.column_stack((gap, -gap)))
        return h, raw, gap, z

    for t in range(1, steps + 1):
        h, raw, gap, z = forward(x)
        delta = 2 * (z - y) / len(x)
        if head != "linear":
            delta = np.where(gap >= 0, delta[:, :1], -delta[:, 1:])
            if head == "top1":
                delta = np.column_stack((delta, -delta)) * (raw > 0)
        dh = (delta @ v.T) * (h > 0)
        gradients = [x.T @ dh, dh.sum(0), h.T @ delta, delta.sum(0)]
        for p, m, s, g in zip(params, mean, var, gradients):
            m *= .9
            m += .1 * g
            s *= .999
            s += .001 * g**2
            p -= .012 * (m / (1-.9**t)) / (np.sqrt(s / (1-.999**t)) + 1e-8)
    return forward


def bank(n):
    axes = np.ones((1, 1)) if n == 1 else np.array([
        [1, 1, 1, 1], [1, -1, 1, -1], [1, 1, -1, -1], [1, -1, -1, 1]]) / 2
    return axes, np.array([1., 2., .5, 1.5])[:n]


def simulate(initial, ratio, axes, alpha):
    # One shared vector displacement, projected on every axis. Port is measured relative to t=0.
    drive = np.outer([0., -ratio/2, -ratio, 0., ratio], np.ones(len(alpha))) @ axes
    m = initial
    data = []
    for step in np.diff(drive, axis=0):
        m = np.clip(m + step @ axes.T, -1, 1)
        data.append(((m - initial) * alpha) @ axes)
    return np.hstack(data), m


def differential(inputs, n):
    require(set(inputs) == {"increments"} and inputs["increments"].shape[1] == 4*n,
            "BLOCKED_VETA4_TARGET_LEAK")
    return inputs["increments"]


def readout(n, ratio, seed, mutation=None):
    rng = np.random.default_rng(seed)
    axes, alpha = bank(n)
    train = rng.uniform(-1, 1, (512, n))
    signals, _ = simulate(train, ratio, axes, alpha)
    fields = {"increments": signals}
    if mutation in ("m0", "absolute"):
        fields[mutation] = train if mutation == "m0" else (train * alpha) @ axes
    x = differential(fields, n)
    # Cartesian slice for each channel, with the other states fixed at zero.
    grid = (np.linspace(-1., 1., 257)[:, None, None] * np.eye(n)).reshape(-1, n)
    truth = np.vstack((grid, rng.uniform(-1, 1, (512, n))))
    signals, final = simulate(truth, ratio, axes, alpha)
    test = differential({"increments": signals}, n)
    centred = x - x.mean(0)
    coef = np.linalg.solve(centred.T @ centred + 1e-5*np.eye(x.shape[1]),
                           centred.T @ (train - train.mean(0)))
    ridge = (test - x.mean(0)) @ coef + train.mean(0)
    mlp = adam(x, train, rng)(test)[-1]
    delta = (test[:, -n:] @ axes.T) / alpha
    # On a plateau use its known final state. On the elastic fiber use the midpoint.
    analytic = np.where(delta < ratio - TOL, 1 - delta,
                        np.where(delta > ratio + TOL, -1 + 2*ratio - delta, 0))
    D = 2 - np.ptp(final, axis=0)
    errors = {name: np.max(np.abs(pred - truth), axis=0)
              for name, pred in (("ridge", ridge), ("mlp", mlp), ("analytic", analytic))}
    slack = min(float(np.min(2*e + D - 2)) for e in errors.values())
    require(slack >= -TOL, "readout bound")
    absolute = ((truth * alpha) @ axes) @ axes.T / alpha
    return dict(n=n, ratio=ratio, seed=seed, erased=D.tolist(), min_slack=slack,
                errors={k: v.tolist() for k, v in errors.items()},
                absolute_error=float(np.max(np.abs(absolute - truth))),
                absolute_erased=(2 - np.ptp(truth, axis=0)).tolist())


def branch(t, b=B):
    drive = np.asarray(t).reshape(-1, 1) * 2 - 1
    return b + (np.clip(-.5 + drive * [-1., 1.], -.5, .5) + .5)


def evaluate(target, codes, sparse_k=1):
    require(target.shape == codes.shape and np.isfinite(codes).all(), "invalid code")
    require(np.all(np.count_nonzero(codes, axis=1) <= sparse_k),
            "BLOCKED_VETA4_SPARSITY_VIOLATION")
    return float(np.max(np.linalg.norm(target - codes @ np.eye(2), axis=1)))


def sparse_experiment(seed, mutation=None):
    rng = np.random.default_rng(seed)
    train = branch(rng.random(512))
    t = np.linspace(0., 1., 4097)
    x = branch(t)
    # Exact least squares on each of the two coordinate axes.
    projected = x[:, None, :] * np.eye(2)
    residual = np.linalg.norm(x[:, None, :] - projected, axis=2)
    optimum = projected[np.arange(len(x)), residual.argmin(axis=1)]
    if mutation == "dense":
        optimum[0] = x[0]
    opt = evaluate(x, optimum)
    hard = evaluate(x, x * (x.argmax(axis=1)[:, None] == np.arange(2)))
    sharp = evaluate(x, np.maximum(0, x - x[:, ::-1]))
    single = np.column_stack((t, np.zeros_like(t)))
    row = dict(seed=seed, optimal=opt, hard=hard, sharp=sharp,
               single=evaluate(single, single @ np.diag([1., 0.])))
    for name in ("relu", "top1"):
        net = adam(train, train, rng, name, steps=600)
        lo, hi = 0., 1.
        require(net(branch(lo))[2].item() > 0 > net(branch(hi))[2].item(), "switch")
        for _ in range(52):
            mid = (lo + hi) / 2
            if net(branch(mid))[2].item() > 0:
                lo = mid
            else:
                hi = mid
        probe = np.vstack((x, branch([lo, hi])))
        _, _, gap, code = net(probe)
        worst = evaluate(probe, code)
        row[name] = dict(error=worst, gap=worst-opt, switch=hi,
                         tie_residual=float(np.abs(gap[-2:]).min()))
    return row


def main(mutation):
    if mutation in ("m0", "absolute"):
        readout(4, .5, SEEDS[0], mutation)
    if mutation == "dense":
        sparse_experiment(SEEDS[0], mutation)
    return dict(**BOUNDARY, fixture="synthetic_stop_bank", numpy=np.__version__,
                A=[stadium(d) for d in (1, 4, 16, 100)],
                B1=[readout(n, ratio, seed) for n in (1, 4)
                    for ratio in (0., .25, .5, .75, 1.) for seed in SEEDS],
                B2=[sparse_experiment(seed) for seed in SEEDS])


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--negative", choices=("m0", "absolute", "dense"))
    try:
        print(json.dumps(main(parser.parse_args().negative), sort_keys=True, allow_nan=False))
    except ValueError as error:
        print(error)
        raise SystemExit(2)
