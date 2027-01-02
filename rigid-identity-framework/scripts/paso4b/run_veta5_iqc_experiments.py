"""BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false"""
import os
import sys

if sys.flags.no_site:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)
for backend in ("OPENBLAS", "MKL", "OMP", "BLIS"):
    os.environ[backend + "_NUM_THREADS"] = "1"
try:
    import numpy as np
except ImportError:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2) from None

import argparse
import json
from math import acos, sin, pi

TOL = 1e-11
D = 3.
BAD = "BLOCKED_VETA5_IQC_CERTIFICATE"
BUDGET = "BLOCKED_VETA5_BUDGET"
SHORT = "BLOCKED_VETA5_UNCOMPENSATED_SHORTAGE"
FLAGS = dict(policy=__doc__, external_support_certified=False,
             external_holdout_used=False, human_review_signed=False)


def check(ok, code=BAD):
    if not ok:
        raise ValueError(code)


def huber(r, z):
    return np.where(abs(z) <= r, z*z/2, r*abs(z) - r*r/2)


def implicit(r, alpha, m, B, rhs):
    """Invert d + 3B q(m+d) = rhs on its piecewise affine graph."""
    # Slopes jump at the two breakpoints of each channel.
    knots = np.r_[-r-m, r-m]
    jumps = np.r_[alpha, -alpha] * (3*B)
    slope, offset = 1., -3*B*float(alpha @ r)
    for j in np.argsort(knots, kind="stable"):
        if rhs <= slope*knots[j] + offset:
            break
        offset -= jumps[j]*knots[j]
        slope += jumps[j]
    return (rhs-offset)/slope


class Loop:
    def __init__(self, rho, k, factor, H, mutation=None):
        self.a = rho**2
        self.K = factor*(1-self.a)
        self.theta = acos((1+self.a-self.K)/(2*rho))
        self.b = sin(self.theta)/5
        self.B = self.b*H
        self.r = np.arange(1, k+1, dtype=float)/k
        self.alpha = self.r/self.r.sum()
        if mutation == "weight":
            self.alpha[0] *= -1
        # Four plant/filter scalars and two vectors. Worst-case insertion sort
        # on 2k knots plus a linear scan, port evaluation and state update.
        self.params = 129 if mutation == "params" else 4+2*k
        self.ops = 1025 if mutation == "ops" else 8*k*k+40*k+32
        check(self.params <= 128 and self.ops <= 1024, BUDGET)
        check(self.B > 0 and np.all(self.r > 0) and np.all(self.alpha >= 0))
        self.delta = 1-self.K/2-self.a
        self.credit = float(self.alpha @ huber(self.r, D))/D**2
        self.threshold = max(0., -self.delta/(self.b*self.credit))
        self.margin = self.delta + (self.B*self.credit if self.delta <= 0 else 0.)
        self.excess = -float("inf")
        self.max_d = self.balance = self.work = self.d2 = self.w2 = 0.
        self.steps = 0

    def initial(self):
        return 0., 0., np.zeros_like(self.r)

    def advance(self, state, w, corrupt=False):
        check(self.margin > 0, SHORT)
        x, old, m = state
        a, K, B, r, alpha = self.a, self.K, self.B, self.r, self.alpha
        q = float(alpha @ m)
        rhs = a*old - K*x + 2*B*q + w
        d = implicit(r, alpha, m, B, rhs)
        n = np.clip(m+d, -r, r)
        Q = float(alpha @ n)
        check(abs(d+3*B*Q-rhs) <= TOL and np.all(abs(m) <= r+TOL))
        if self.delta <= 0:
            check(abs(d) <= D+TOL, SHORT)
        dv = float(alpha @ (n*n-m*m))/2
        dy = (K*((x+d)**2-x*x)+a*(d*d-old*old))/2
        motion = float(alpha @ ((n-m)**2))
        plastic = float((alpha*r) @ abs(m+d-n))
        loss = float(alpha @ huber(r, d))
        # Corrupt the storage increment as seen by the KYP monitor.
        if corrupt:
            dy += 1.
        diff = (Q-q)*d
        residual = dy + self.delta*d*d + a*(d-old)**2/2 + B*(Q*d+2*diff) - w*d
        excess = max(abs(residual), abs(Q*d-dv-motion/2-plastic),
                     motion-diff, loss+dv-Q*d,
                     dy+B*dv+self.delta*d*d+a*(d-old)**2/2+B*(loss+2*motion)-w*d,
                     dy+B*dv+self.margin*d*d/2-w*w/(2*self.margin))
        check(np.isfinite(excess) and excess <= TOL)
        self.steps += 1
        self.balance = max(self.balance, abs(residual))
        self.excess = max(self.excess, excess)
        self.max_d = max(self.max_d, abs(d))
        self.work += plastic
        self.d2 += d*d
        self.w2 += w*w
        return x+d, d, n

    def prescribe(self, state, target):
        # Ideal displacement actuator. The reaction is internal to the
        # simulator. Solve the actual implicit force equation independently.
        x, old, m = state
        q = float(self.alpha @ m)
        Q = float(self.alpha @ np.clip(m+target, -self.r, self.r))
        w = self.K*x-self.a*old+target+self.B*(3*Q-2*q)
        out = self.advance(state, w)
        check(abs(out[1]-target) <= TOL)
        return out

    def report(self):
        return dict(steps=self.steps, max_d=self.max_d, excess=self.excess,
                    balance=self.balance, plastic=self.work, margin=self.margin,
                    d2=self.d2, w2=self.w2)


def open_work(loop):
    x = old = v = work = 0.
    for i in range(2048):
        u = sin(pi*i/256)
        d = loop.a*old-loop.K*x+loop.b*(3*u-2*v)
        work += d*u
        x, old, v = x+d, d, u
    check(work < 0)
    return work


def sweep(rho, k, factor, amplitude=.24):
    sg = (1-rho)/2  # strict supremum, excluded
    grid = [sg/2, sg, 0.1, 0.5, 1., 2., 4., 8., 16.]
    accepted, exits = [], []
    for H in grid:
        loop = Loop(rho, k, factor, H)
        check((loop.margin > 0) == (H > loop.threshold))
        if loop.margin <= 0:
            continue
        state = loop.initial()
        for i in range(256):
            w = amplitude*sin(loop.theta*i) if i < 160 else 0.
            try:
                state = loop.advance(state, w)
            except ValueError as failure:
                if str(failure) != SHORT or loop.margin <= 0:
                    raise
                exits.append(dict(H=H, first_outside=i, **loop.report()))
                break
        else:
            accepted.append(dict(H=H, **loop.report()))
    check(accepted[-1]["H"] == 16.)
    return dict(rho=rho, k=k, factor=factor, b=loop.b, delta=loop.delta, credit=loop.credit,
                params=loop.params, ops=loop.ops, ordinary_work=open_work(loop),
                passive_positive_H=False, sg_sup=sg, iqc_inf=loop.threshold,
                iqc_sup="infinity", grid=grid, amplitude=amplitude, exits=exits, certified=accepted, factor_at_16=16/sg)


def estimate(observed, h):
    return -(observed[:, 2]-2*observed[:, 1]+observed[:, 0])/h


def probes(eps, seed):
    loop = Loop(.95, 4, 3, 8.)
    rng = np.random.default_rng(seed)
    h = .125
    obs = np.zeros((4, 3))
    # Both preparations restart from the same state. Only readout is noisy.
    for j, tau in enumerate(loop.r):
        for i, t in enumerate((tau-h, tau, tau+h)):
            for sign in (-1., 1.):
                state = loop.prescribe(loop.initial(), sign*2)
                state = loop.prescribe(state, -2*t)
                obs[j, i] -= (float(loop.alpha @ state[2])+rng.uniform(-eps, eps))/2
    weights = estimate(obs, h)
    err = float(max(abs(weights-loop.alpha)))
    check(err <= 4*eps/h + TOL and loop.delta < 0 and loop.work > 0)
    return dict(seed=seed, eps=eps, h=h, estimate=weights.tolist(), error=err,
                bound=4*eps/h, **loop.report())


def controls():
    v = (np.clip(1.+1., -1., 1.)-1.) - (np.clip(.5+.5, -1., 1.)-.5)
    ratios = []
    for nu in (.1, .01, .001):
        d = 1+1/nu
        ratios.append(float(huber(1., d))/d**2)
        check(ratios[-1] < nu)
    x, m = 2., 1.
    for i in range(32):
        d = implicit(np.ones(1), np.ones(1), np.array([m]), 1., x+2*m)
        m = float(np.clip(m+d, -1., 1.))
        x += d
        check(d == 2**i and m == 1.)
    check(v*v == .25 and v*.5 == -.25 and x == 1+2**32)
    return dict(lhs=float(v*v), rhs=float(v*.5), ratios=ratios, x32=x, d31=d)


def run(mutation):
    if mutation:
        loop = Loop(.95, 4, 3, .01 if mutation == "shortage" else 8., mutation)
        loop.advance(loop.initial(), 1., corrupt=mutation == "kyp")
        raise AssertionError("mutation escaped")
    return dict(**FLAGS, fixture="synthetic_popov_resonator", numpy=np.__version__,
                C1=[sweep(p, k, f) for p in (.95, .99) for k in (2, 4) for f in (1, 3)],
                low_drive=[sweep(.99, k, 3, .03) for k in (2, 4)],
                C2=[probes(e, s) for e in (0., .001, .01) for s in (11, 29, 47)],
                C3=controls())


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("--negative", choices=("weight", "kyp", "params", "ops", "shortage"))
    try:
        print(json.dumps(run(cli.parse_args().negative), sort_keys=True, allow_nan=False))
    except ValueError as failure:
        print(failure)
        raise SystemExit(2)
