"""Deterministic synthetic controls in normalized chart units. No external samples."""
import json
import sys

if sys.flags.no_site:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)
try:
    import numpy as np
except ImportError:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)


def check(condition, label):
    if not np.all(condition):
        raise AssertionError(label)


def close(x, y):
    np.testing.assert_allclose(x, y, rtol=0, atol=2e-12)


def cover_controls():
    panel = np.linspace(0, 1, 9)
    x = np.linspace(0, 1, 4097)
    radius = np.min(abs(x[:, None] - panel), axis=1)
    # CE-1: compactly supported smooth bump between two adjacent probes.
    def well(z):
        t = (z - 1/16) * 32
        inside = abs(t) < 1
        out = np.ones_like(z)
        out[inside] -= np.exp(1 - 1/(1 - t[inside]**2))
        return out
    close(well(panel), 1)
    close(well(x).min(), 0)
    # CE-2a: missing endpoint. CE-2b: optimistic modulus. CE-2c: undersized radius.
    close((1 - panel[:-1]).min(), 1/8)
    check((1 - x).min() < (1 - panel[:-1]).min(), "CE-2a")
    cone = 1 - 2*radius
    check(cone.min() < 1 - radius.max(), "CE-2b")
    check(cone.min() < 1 - 2/32, "CE-2c")
    close(cone.min(), 1 + 1/8 - 1/8 - 2/16)
    single = 1 - abs(x - .5)
    close([single.min(), 1 + 1/8 - 1/8 - 3/4], [.5, .25])
    # Shubert-Piyavskii lower envelope with nonconstant lower bounds.
    lower = 1 - panel/2 - .01
    sp = (lower - abs(x[:, None] - panel)).max(axis=1)
    check((lower.min() - radius.max() <= sp) & (sp <= 1 - x/2), "envelope")
    u = np.ones(1024)
    u[0] = 0
    close([u.mean(), u.min()], [1023/1024, 0])
    # CE-5a/b/c: independent false positives, disjoint errors, common error.
    alpha, n = .01, 64
    check(1 - (1-alpha)**n > .47, "CE-5a")
    errors = np.arange(100)[None, :] == np.arange(n)[:, None]
    close(np.any(errors, axis=0).mean(), n*alpha)
    close(np.any(np.repeat(errors[:1], n, axis=0), axis=0).mean(), alpha)
    check(1 - (1-alpha/n)**n <= alpha, "simultaneous")
    check(np.all(errors, axis=0).mean() <= errors[0].mean(), "IUT")
    p = np.array([.01, .25, .5])
    size = np.ceil(np.log(n/alpha)/p)
    miss = (1-p)**size
    check((np.exp(-size*p/(1-p)) <= miss) & (miss <= np.exp(-size*p)), "iid misses")
    check(n*miss <= alpha, "uniform cover")
    # Paper IV: a radius term in the alternative reduces available headroom.
    tn, tz, le, omega = .02, .01, .01, .04
    for gap, expected in [(.08, False), (.12, True)]:
        estimate = 1-gap+tz+omega+2*le
        check((estimate < 1-tn-2*le) == expected, "Paper IV")
    return float(radius.max())


def mass(cost, damage):
    positive = damage > 0
    return np.min(cost[positive]/damage[positive], initial=np.inf)


def bridge_controls():
    x = np.linspace(0, 1, 257)
    # CE-4a-i and ii: identical panel readings, unseen finite ratio or cheap motion.
    damage = np.maximum(x-.5, 0)
    check(np.isinf(mass(np.ones_like(x[:129]), damage[:129])), "CE-4a-i")
    close(mass(np.ones_like(x), damage), 2)
    close(mass(damage**2, damage), 1/256)
    # CE-4b: positive cutoff hides ratios tending to zero.
    close(mass(x[x >= .5]**2, x[x >= .5]), .5)
    for k in range(1, 17):
        z = np.array([0., 2.**-k, 1.])
        close(mass(z*z, z), 2.**-k)
    close(mass(3-x, 1+x), (3-1)/(1+1))
    # CE-6. |x| is injective on the panel, but identifies both endpoints.
    panel = np.array([-1., -.5, 0., .25, .75])
    latent = abs(panel[:, None] - panel)
    obs = abs(abs(panel[:, None]) - abs(panel))
    close(latent[obs == 0].max(), 0)
    check(latent[obs <= 2*.25].max() + 2*.25 >= 2, "CE-6")
    # CE-7. Positive affine margin with an independently assigned hidden label.
    score = 1 + x
    labels = x != .5
    check(np.all(labels[::256]) and np.any((score > 0) != labels), "CE-7")
    # prop:wedge-energy-regimes. Only minimum-cost contractions in these sectors.
    R = 1/np.sqrt(3)
    d = R*x
    close(mass(d*d, d), R/256)
    close(mass(1+d*d, d), 4/np.sqrt(3))
    close([R**2, 1+R**2], [1/3, 4/3])
    check(mass(np.r_[1+d*d, 0.], np.r_[d, R]) == 0, "enlarged sector")


def legibility(low, high, cut, quant, noise):
    # Matched rows of class zero, with a flipped target and a same-class sham.
    m = np.minimum(np.min(high, axis=1)-cut, cut-np.max(low, axis=1))
    clauses = np.clip(np.column_stack((
        np.min(high, axis=1)-np.max(low, axis=1), m-noise,
        cut-np.max(low[:, 1:], axis=1), high[:, 0]-cut,
        cut-np.max(low[:, :2], axis=1),
        np.minimum(np.min(high, axis=1)-quant, quant-np.max(low, axis=1)))), 0, 1)
    close(clauses.min(axis=1), np.minimum(clauses[:, 1], clauses[:, 5]))
    return clauses


def sensitivities():
    rng = np.random.default_rng(410)
    low = rng.uniform(.1, .6, (4096, 3))
    high = rng.uniform(.4, .9, (4096, 2))
    r = 1/32
    first = legibility(low, high, .5, .46, 1/16)
    second = legibility(low+rng.uniform(-r, r, low.shape),
                        high+rng.uniform(-r, r, high.shape), .5, .46, 1/16)
    check(abs(first.min(axis=1)-second.min(axis=1)) <= r+1e-15, "legibility")
    # Realize opposite changes in two losses sharing the same moving reference.
    def scores(t):
        center, own, rival = .5+t, .75-t, .25-t
        gap = abs(center-rival)-abs(center-own)
        jump = abs((.75+t)-(.5-t))
        difference = min(jump, .5-t)
        clauses = legibility(np.full((1, 3), .25-t), np.full((1, 2), .75+t), .5, .5, 1/16)
        return np.array([.25+t, gap, 1-jump, difference, gap, clauses.min()]), clauses[0, 0]
    base, l1 = scores(0)
    perturbed, l1p = scores(r)
    sharp = abs(perturbed-base)/r
    close(sharp, [1, 4, 2, 2, 4, 1])
    check(sharp <= [1, 4, 2, 2, 4, 2], "conservative")
    close(l1p-l1, 2*r)
    return sharp.tolist()


def truncation():
    eps = 1/64
    k = next(i for i in range(1, 100) if .25**i/3 <= eps**2/2)
    box = .5**np.arange(1, 513)
    residual = np.minimum(box, eps/np.sqrt(2*k))
    residual[k:] = box[k:]
    check(np.sum(residual**2) <= eps**2, "hilbBox")
    close(np.sum(box[k:]**2), .25**k/3)
    check(np.linalg.norm(np.ones(512-k)) > eps, "unit cube")
    return k


if __name__ == "__main__":
    bridge_controls()
    print(json.dumps(dict(verdict="INFIMUM_COVERAGE_PASS", radius=cover_controls(),
                          sharp=sensitivities(), truncation=truncation(),
                          external_support_certified=False, external_holdout_used=False,
                          human_review_signed=False)))
