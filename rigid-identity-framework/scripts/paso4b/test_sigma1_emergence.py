"""Synthetic finite controls for autonomous and control-conditioned self-models."""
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


def close(a, b):
    np.testing.assert_allclose(a, b, atol=2e-12, rtol=0)


def obstructions():
    # CE-1A: two constant maps have disjoint fixed loci, identity reconstructs exactly.
    x = np.linspace(-1, 1, 513)
    check(not np.any((x == -1) & (x == 1)), "CE-1A")
    for L in (0., .25, .5, .875):
        f = L*x
        close(np.max(abs(f-x)), 1-L)
        defects = abs(f[[0, -1]]-x[[0, -1]])
        close(defects, 1-L)
        close(defects.sum(), (1-L)*np.ptp(x))
    # CE-1B: translations of F_2^3 have full support in the discrete metric.
    bits = np.arange(8)
    images = np.bitwise_xor.outer(bits, bits)
    close(np.sort(images, axis=1), np.tile(bits, (8, 1)))
    for p in bits:  # every strict contraction of a discrete equidistant set is constant
        check(np.count_nonzero(images[p] != p) == 7, "CE-1B")
    unit = (x+1)/2
    # CE-2A/B. F={0} vs a central constant control, same diameter but different R_F.
    for p, radius in ((0, 1), (.5, .5)):
        RF = np.max(abs(unit-p))
        close(RF, radius)
        close(np.max(abs(.5*unit+.5*p-unit)), RF/2)
        check((RF/2 <= .4) == (p == .5), "radius obstruction")
    close(np.max(abs(.5*unit+.25-unit)), .25)
    # CE-3A: weak identity vs constant update with endpoint floor 1/2.
    close(np.min(np.maximum(unit, 1-unit)), .5)
    # CE-3B: all neutral phases face the antipodal obstruction, even at L=0.
    phase = np.arange(1024)/1024
    for p in (0., .25, .375):
        diff = abs(phase-p)
        close(np.max(np.minimum(diff, 1-diff)), .5)
    for depth in range(1, 12):
        ref = np.arange(24) % 2
        b = ref.copy()
        b[depth-1] ^= 1
        shift = lambda t: np.r_[0, 1-t[:-1]]
        cut = lambda t: np.r_[t[:depth], ref[depth:]]
        gap = abs(cut(shift(b))-shift(cut(b)))
        close(gap @ (2*3.**-np.arange(1, 25)), 2*3.**(-depth-1))


def calibration():
    x = np.linspace(-1, 1, 1025)
    # L0=0, beta=1. Two distinct fixed functions and no sup-distance decay.
    T = lambda f: np.full_like(f, f[len(x)//2])
    a, b = np.zeros_like(x), np.ones_like(x)
    close(T(a), a)
    close(T(b), b)
    close(np.max(abs(T(a)-T(b))), 1)
    # A1: affine; A2: cubic observation; A3: reflection sham and nonzero bias.
    for label, observe, sham, beta, fixed in [
        ("A1", x/4, slice(None), .25, x/3),
        ("A2", x**3/8, slice(None), .5, x**3/4),
        ("A3", x/4+.125, slice(None, None, -1), .25, x/5+1/6),
    ]:
        def update(f):
            return observe+beta*f[sham]
        close(update(fixed), fixed)
        check(np.ptp(fixed) > .1 and np.max(abs(np.diff(fixed)/np.diff(x))) < 1, label)
        f = np.zeros_like(x)
        for n in range(60):
            check(np.max(abs(f-fixed)) <= beta**n*np.max(abs(fixed))+2e-12, label)
            f = update(f)
        close(f, fixed)
        close(np.max(abs(f+f[::-1])), 1/3 if label == "A3" else 0)
        check(np.max(abs(f-x)) <= np.max(abs(update(x)-x))/(1-beta)+2e-12, label)


def tracking():
    # B1. Same commands, 200 seeded schedules, affine fibre dynamics with bounded defect.
    rng = np.random.default_rng(9173)
    schedules = rng.uniform(-.4, .4, size=(200, 80))
    x = rng.uniform(-1, 1, 200)
    m = np.zeros_like(x)
    e0 = abs(x-m)
    L, defect = .5, 1/128
    for n, action in enumerate(schedules.T, 1):
        x = L*x+action
        m = L*m+action+defect*np.sign(action)
        check(abs(x-m) <= L**n*e0+defect*(1-L**n)/(1-L)+2e-12, "B1")
    # The two hidden successors of a single code require half their diameter.
    successors = np.array([-.25, .25])
    close(np.max(abs(successors-successors.mean())), np.ptp(successors)/2)
    # Synthetic coordinate distortion. An anisotropic encoder conjugates a scaled
    # quarter turn. The pullback norm measures the length after decoding.
    encoder = np.diag([2.6822, 1.])
    decoder = np.linalg.inv(encoder)
    step = encoder @ np.array([[0., -.5], [.5, 0.]]) @ decoder
    norms = [np.linalg.norm(step, 2), np.linalg.norm(decoder @ step @ encoder, 2)]
    close(norms, [1.3411, .5])
    for d in range(9, 32):
        check(3*512 < 3**d, "split comparator excluded")
    close(3*3.**-9, 1/6561)
    return dict(schedules=len(schedules), operator_norms=norms)


if __name__ == "__main__":
    obstructions()
    calibration()
    print(json.dumps(dict(verdict="SIGMA1_EMERGENCE_PASS", **tracking(),
                          external_support_certified=False, external_holdout_used=False,
                          human_review_signed=False)))
