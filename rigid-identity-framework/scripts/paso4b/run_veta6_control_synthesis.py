"""BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false"""
import os
import sys

if sys.flags.no_site:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)
for backend in ("OPENBLAS", "MKL", "OMP", "BLIS", "VECLIB_MAXIMUM", "NUMEXPR"):
    os.environ[backend + "_NUM_THREADS"] = "1"
try:
    import numpy as np
    from scipy.linalg import eigvalsh
except ImportError:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2) from None

import argparse
import itertools
import json
from math import pi, sin, sqrt
from run_veta5_iqc_experiments import Loop, implicit

TOL = 1e-11
K0, P0, DELTA = .1001, .95, 1e-5
EPS_U, EPS_Y, D, H = .0001, .0001, 4., .125
FLAGS = dict(policy=__doc__, external_support_certified=False, external_holdout_used=False,
             human_review_signed=False, evidence="internal_synthetic_controlled_experiment")


def check(ok, reason="INVARIANT"):
    if not ok:
        raise ValueError("BLOCKED_VETA6_" + reason)


def check_size(k, extra_params=0, extra_ops=0):
    # Normalized per-step resource model of V5 plus nominal feedback and monitor.
    params, ops = 10+2*k+extra_params, 8*k*k+40*k+64+extra_ops
    check(params <= 128 and ops <= 1024, "BUDGET")
    return [params, ops]


def next_state(K, p, B, r, alpha, state, w):
    x, v, m = state
    rhs = p*v-K*x+2*B*(alpha@m)+w
    d = implicit(r, alpha, m, B, rhs)
    n = np.clip(m+d, -r, r)
    check(abs(d+3*B*(alpha@n)-rhs) < TOL)
    return x+d, d, n


def check_energy(value, cap):
    check(value <= cap+TOL, "ENERGY")


def domain(k, feedback, overdrive=False):
    loop = Loop(.99, k, 3, feedback)
    K, p, B, r, a = loop.K, loop.a, loop.B, loop.r, loop.alpha
    eta, g = loop.margin/2, .5/loop.margin
    L = K+p+B*a.sum()+.5/g
    cap = 9/(2*L)
    # Detectability bound in persistent_decay. Absorb memory as a bounded residual.
    ell = .99*min(eta/(9*(1-p)**2+2*K*p), .5*p/(9*p*p+2*K*p))
    q = 1-2*K*ell
    residual = ell*(1.5*(5*B*(a@r))**2+K*B*(a@(r*r)))
    vmax = (cap+residual/(1-q))/2
    radius = sqrt(min((cap-vmax)/g, ((1-q)*vmax-residual)/(g+9*ell)))
    check(0 < q < 1 and 0 < vmax < cap and radius > 0)
    shape = np.array([sin(loop.theta*i) if i < 160 else 0. for i in range(256)])
    safe = sqrt(cap/(g*(shape@shape)))

    def replay(amplitude, mode="outside"):
        state = loop.initial()
        excess = peak = energy = paid = diss = 0.
        for i, s in enumerate(shape):
            w = amplitude*(sin(loop.theta*i) if mode == "persistent" else s)
            old = state[1]
            paid += g*w*w
            if mode == "finite":
                check_energy(paid, cap)
            if mode != "outside":
                check_energy(energy+g*w*w, cap)
            state = next_state(K, p, B, r, a, state, w)
            x, d, n = state
            peak = max(peak, abs(d))
            if abs(d) > 3:
                check(mode == "outside")
                return dict(first=i, step=d)
            new = .5*(K*x*x+p*d*d+B*(a@(n*n)))
            diss += eta*d*d
            excess = max(excess, new+diss-paid, d*d-2*L*(energy+g*w*w),
                         new+eta*d*d+.5*p*(d-old)**2-energy-g*w*w)
            if mode == "persistent":
                excess = max(excess, new-vmax, new-q*energy-(g+9*ell)*radius**2-residual)
            energy = new
        check(excess < TOL)
        return dict(first=None, peak=peak, excess=excess, paid=paid)

    exit_row = replay(.24)
    check(exit_row["first"] is not None)
    if overdrive:
        replay(1.01*safe, "finite")
    below = [replay(safe*f, "finite") for f in (.5, 1.)]
    lo, hi = safe, .24
    for _ in range(26):
        mid = (lo+hi)/2
        if replay(mid)["first"] is None:
            lo = mid
        else:
            hi = mid
    return dict(k=k, H=feedback, B=B, margin=loop.margin, Emax=cap, Vmax=vmax, ell=ell,
                R=radius, q=q, persistent=replay(radius, "persistent"), safe=safe,
                below=below, bracket=[lo, hi], ratio=hi/safe, exit=exit_row,
                resources=check_size(k))


def fir(h):
    # Prescribe the two graph points at each time via d = z - m.
    m = np.zeros(2)
    for z in (np.array([1., 0.]), np.array([2., 1.])):
        d = z-m
        s = np.clip(m+d, -1., 1.)
        p = m+d-s
        product = ((s[0]-s[1])-h*(m[0]-m[1]))*(p[0]-p[1])
        m = s
    return product


def cycles(B):
    # Two finite preparations from rest followed by exactly the same forcing.
    u = np.array([[-35., -17.], [-241/8, -161/8]])
    drive = [40., 9., 27., -40., -9., -27.]*64
    rows = []
    for prep in u:
        state = (0., 0., np.zeros(1))
        for w in prep:
            state = next_state(1., 0., B, np.ones(1), np.ones(1), state, w)
        out = []
        for w in drive:
            state = next_state(1., 0., B, np.ones(1), np.ones(1), state, w)
            out.append(state[1])
        rows.append(np.array(out))
    diff = rows[0]-rows[1]
    return dict(B=B, input2=float(np.sum((u[0]-u[1])**2)),
                tail2=[float(diff[:n]@diff[:n]) for n in (6, 96, 384)],
                first6=diff[:6].tolist(), last6=diff[-6:].tolist())


def incremental():
    rng = np.random.default_rng(6)
    m = np.zeros(2)
    fibre = np.array([-.5, .5])
    work = out = motion = excess = 0.
    for w in rng.uniform(-4., 4., size=(384, 2)):
        # d + s = w, s = clip(m + d)
        n = np.clip((m+w)/2, -1., 1.)
        d = w-n
        check(np.allclose(n, np.clip(m+d, -1., 1.), rtol=0., atol=TOL))
        motion += ((n[0]-n[1])-(m[0]-m[1]))**2
        work += (w[0]-w[1])**2
        out += (d[0]-d[1])**2
        excess = max(excess, out+motion+(n[0]-n[1])**2-work)
        m = n
        fibre = np.clip(fibre, -1., 1.)
    return dict(gain=sqrt(out/work), excess=excess, difference=fibre[1]-fibre[0],
                fir=fir(.5), cycles=[cycles(1.), cycles(5.)])


def synthesize(r, infeasible=False):
    # Public class constraints only: unit mass and known radius support.
    check(np.min(r) > 0 and np.max(r) <= 1.)
    credit = np.min(r/D-r*r/(2*D**2))
    for B in ([.0001] if infeasible else [.0001, .0005, .001, .002, .004]):
        margin = 1-(K0+DELTA)/2-(P0+DELTA)+B*credit
        if margin <= 0:
            continue
        eta, g = margin/2, 1/margin
        L = K0+P0+2*DELTA+B+.5/g
        eig = eigvalsh([[margin-eta, -.5], [-.5, g]])
        xi = 2*DELTA*D+EPS_U+5*B
        if eig[0] > 0 and H+xi < min(np.diff(r)) and 2*(max(r)+H)+xi < D:
            return dict(B=B, margin=margin, eta=eta, g=g, Emax=D**2/(2*L),
                        eig=eig.tolist(), xi=xi, ceiling=4*(EPS_Y+2*xi)/H)
    check(False, "SCHUR")


def estimate(packet):
    check(set(packet) == {"readings", "h"}, "LEAK")
    obs = -.5*packet["readings"].sum(axis=2)
    return -(obs[:, 2]-2*obs[:, 1]+obs[:, 0])/packet["h"]


def signed_work(K, p, B):
    # Additional diagnostic, same 2048-point input as the open-port test in C1.
    x = d = u = work = 0.
    for i in range(2048):
        n = sin(pi*i/256)
        d = p*d-K*x+B*(3*n-2*u)
        x += d
        work += n*d
        u = n
    return work


def probe(i, j, seed, leak=None):
    K, p = np.nextafter(K0+i*DELTA, K0), np.nextafter(P0+j*DELTA, P0)
    check(abs(K-K0) <= DELTA and abs(p-P0) <= DELTA, "BOX")
    r, a = np.array([.5, 1.]), np.array([.375, .625])
    check(abs(a.sum()-1) < TOL and np.all(a >= 0))
    design = synthesize(r)
    B, xi = design["B"], design["xi"]
    rng = np.random.default_rng(seed)
    m0 = rng.uniform(-r, r)
    readings = np.empty((2, 3, 2))
    peak = drift = spent = 0.
    for k, tau in enumerate(r):
        for s, t in enumerate((tau-H, tau, tau+H)):
            for l, sign in enumerate((-1., 1.)):
                state = (0., 0., m0.copy())
                cost = .5*B*(a@(m0*m0))
                for target in (2.*sign, -2*t):
                    x, v, _ = state
                    # Only nominal coefficients and measured kinematics reach the actuator.
                    command = target+K0*x-P0*v
                    w = command+rng.uniform(-EPS_U, EPS_U)
                    check(abs(target)+xi < D)
                    state = next_state(K, p, B, r, a, state, w)
                    cost += design["g"]*w*w
                    drift = max(drift, abs(state[1]-target))
                    peak = max(peak, abs(state[1]))
                spent = max(spent, cost)
                readings[k, s, l] = a@state[2]+rng.uniform(-EPS_Y, EPS_Y)
    packet = dict(readings=readings, h=H)
    if leak:
        packet[leak] = m0 if leak == "m0" else (K, p)
    weights = estimate(packet)
    error = max(abs(weights-a))
    check(error <= design["ceiling"]+TOL and peak < D and drift <= xi+TOL)
    return dict(i=i, j=j, seed=seed, work=signed_work(K, p, B), peak=peak, drift=drift, error=error,
                weights=weights.tolist(), spent=spent, steps=24)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--negative")
    bad = parser.parse_args().negative
    if bad == "box":
        probe(2, 0, 6)
    if bad == "schur":
        synthesize(np.array([.5, 1.]), True)
    if bad == "energy":
        domain(2, 1, overdrive=True)
    if bad in ("plant", "m0"):
        probe(1, 1, 6, bad)
    if bad == "fir":
        check(fir(.5) >= 0, "FIR")
    check_size(4, 128 if bad == "params" else 0, 1024 if bad == "ops" else 0)
    check(bad is None)
    report = dict(**FLAGS, fixture="uncertain_force_bank",
                  D1=[domain(k, b) for k in (2, 4) for b in (1, 2)],
                  D2=incremental(), design=synthesize(np.array([.5, 1.])),
                  D3=[probe(*args) for args in itertools.product((-1, 0, 1), (-1, 0, 1), (6, 16, 26))])
    print(json.dumps(report, sort_keys=True, allow_nan=False))


if __name__ == "__main__":
    try:
        main()
    except ValueError as failure:
        print(failure)
        raise SystemExit(2) from None
