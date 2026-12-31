"""BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false"""
import sys
if sys.flags.no_site:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)

import os
for library in ("OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS", "OMP_NUM_THREADS", "BLIS_NUM_THREADS"):
    os.environ[library] = "1"

import argparse
import hashlib
import io
import json
from pathlib import Path
import zipfile
from scipy.io import loadmat, savemat
from m3_emps_integrator_models import (
    Blocked, Plant, FAMILIES, N, POLICY, SEEDS, STEPS, TOL, advance, budget, derivative_errors,
    dry_fixture, fit_m3, fit_rival, m3_cost, m4_reversal_init, np, predict, projected_fit,
    replay_stops, require, recurrent,
)

EMPS_SHA = "f0e575c2aba2cb1e236516eefb17674b7e1e4a28de6bfcdc5b5ad68193ef9f59"
SMA_SHA = "3db75d507b689284c52bf4d46ff436bd09bbf749ac59b651a5e87bff68d81d6c"
HISTORICAL = {  # Camino 1C, EJECUCION_CAMINO1C.md, integrated validation, percent VR.
    "QICN_stop_cl": (.485402, 77.897), "QICN_stop_ff": (.471146, 79.176),
    "QICN_stop_ff_matched": (.272684, 93.024), "LINEAR_SS": (.119729, 98.655),
    "R_gru": (1.259447, -48.805), "R_leaky": (.168769, 97.328), "R_narx": (.877917, 27.695),
}
DRY = "synthetic_integrator_dry_run"
REAL = "retrospective_external_benchmark_uncertified"


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def noiseless(z, r, a):
    return np.clip(z[..., None], -r, r) @ a


def reverse_load(q, axes, radii, initial, pulse):
    """Two separate trials. Return the per-weight port columns after averaging."""
    a, b = (np.clip(initial + s*(axes @ pulse), -radii, radii) for s in (-1, 1))
    d = -2*q @ axes.T
    z = -(np.clip(a+d, -radii, radii)+np.clip(b+d, -radii, radii))/2
    return z[..., :, None]*axes


def train_reversal(seed, eps):
    rng = np.random.default_rng(seed)
    axes = np.array([[1., 0.], [.6, .8]])
    r = np.array([1., 2., 3.])
    c, radii = np.repeat(axes, 3, axis=0), np.tile(r, 2)
    truth = np.array([.7, 1.1, .4, .8, .3, 1.2])
    m = rng.uniform(-radii, radii)
    pulse = np.linalg.solve(axes, [7., 7.])
    h = .8
    grid = r[:, None] + h*np.array([-1., 0., 1.])
    curves = []
    for i, axis in enumerate(axes):
        # Dual displacement isolates the chosen oblique axis, unit readout projects the port.
        probes = grid[..., None]*np.linalg.solve(axes, np.eye(2)[i])
        X = reverse_load(probes, c, radii, m, pulse)
        clean = (X @ axis) @ truth
        require(np.allclose(clean, noiseless(grid, r, truth[3*i:3*i+3]), atol=TOL, rtol=0),
                "BLOCKED_REVERSAL")
        curves.append(clean + rng.uniform(-eps, eps, clean.shape))
    init = m4_reversal_init(np.stack(curves), r, h).ravel()
    X, V = [reverse_load(rng.uniform(-4, 4, (count, 2)), c, radii, m, pulse)
            .transpose(0, 2, 1).reshape(-1, 6) for count in (80, 64)]
    target = X @ truth + rng.uniform(-eps, eps, len(X))
    row = dict(seed=seed, eps=eps, updates=STEPS, **budget(24, 110))
    for name, start in [("M4", init), ("random", rng.uniform(0., 1.5, 6))]:
        out = projected_fit(X, target, start)
        row[name] = dict(init_max=float(abs(start-truth).max()),
                         final_max=float(abs(out-truth).max()),
                         test_rmse=float(np.sqrt(np.mean((V @ (out-truth))**2))))
    return row


def noise_experiment():
    rows, fits = [], []
    r, a = np.array([1., 2., 3.]), np.array([6., 1., 4.])
    t = np.linspace(0, 4, 401)
    for seed in SEEDS:
        rng = np.random.default_rng(seed)
        for eps in (0., .0001, .001, .01):
            fits.append(train_reversal(seed, eps))
            # A common transcript for two different banks on the whole test grid.
            left = noiseless(t, r, eps*np.array([0., 8., 0.]))
            right = noiseless(t, r, eps*np.array([6., 0., 4.]))
            mid = (left+right)/2
            deviation = max(abs(mid-left).max(), abs(mid-right).max())
            est = 2*mid[200]-mid[100]-mid[300]
            for h in (.25, .5, 1., 1.5):
                q = 2+h*np.array([-1., 0., 1.])
                # Signed branches from the same arbitrary pre-state.
                m = rng.uniform(-r, r)
                branches = np.array([np.clip(np.clip(m+s*7, -r, r)-2*q[:, None], -r, r) @ a
                                     for s in (-1, 1)])
                clean = -branches.mean(axis=0)
                noisy = -(branches+rng.uniform(-eps, eps, branches.shape)).mean(axis=0)
                stencil = np.array([-1., 2., -1.])/h
                bias = float(stencil @ clean-1)
                # Constant 2 for support of the scalar zonotope.
                support = np.abs(np.array([-h, 0., h])) * (a @ r)
                worst_support = support + eps*np.array([1., -1., 1.])
                rows.append(dict(seed=seed, eps=eps, h=h, bias=bias, valid=h <= 1.,
                                 error=float(abs(stencil @ noisy-1)), upper=4*eps/h,
                                 worst=float(abs(stencil @ (clean+np.sign(stencil)*eps)-1)),
                                 support_error=float(abs(-.5*stencil @ worst_support-a @ r)),
                                 support_bound=2*eps/h, midpoint_residual=float(deviation),
                                 minimax_floor=4*eps, midpoint_risk=float(max(abs(est), abs(est-8*eps)))))
    short = [-float(np.clip(m+np.array([1., -1.]), -1., 1.).mean()) for m in (1., -1.)]
    # Scalar worst-case shortfall, including an exact reset at d=2.
    shortfall = []
    for d in (0., 1., 1.9, 2., 3.):
        states = np.linspace(-1., 1., 65)
        z = np.linspace(-1., 1., 65)[:, None]
        p, n = (np.clip(states+sign*d, -1., 1.) for sign in (1., -1.))
        response = -(np.clip(p-2*z, -1., 1.)+np.clip(n-2*z, -1., 1.))/2
        shortfall.append(dict(pulse=d, residual=float(abs(p-1).max()),
                              bound=max(0., 2-d), loading_max=float(abs(response-z).max())))
    return dict(rows=rows, training=fits, undersaturated=short, shortfall=shortfall)


def protocols():
    yield "single", np.array([6.])
    yield "oscillation", np.diff(np.r_[0., np.tile([2., 4., 6., 4., 2., 0., -2., -4., -6., -4., -2., 0.], 2)])
    for k in (0, 5, 20, 80):
        yield "pause_"+str(k), np.r_[6., np.zeros(k)]
    # s=1, t=3, A=4, B=2. Return to the first reversal, then descend to 2t.
    yield "nested", np.array([12., -2., -2., 2., -2., -2.])


def multirate():
    scores, runs, checks = [], [], []
    for n in (2, 3):
        r = np.array([1., 3., 5.])[:n]
        a = np.array([1., .6, .3])[:n]
        level = float(r @ a)
        for seed in SEEDS:
            rng = np.random.default_rng(seed)
            dx = rng.uniform(-3., 3., (24, 32))
            dx[rng.random(dx.shape) < .15] = 0.
            dx[0] = rng.uniform(-12., 12., 32)
            y = replay_stops(dx, r) @ a
            models = {}
            for family in FAMILIES:
                theta, fit = fit_rival(family, dx/6, y/level, seed)
                models[family] = theta
                runs.append(dict(d=n, seed=seed, model=family, **fit))
            for kind, q in protocols():
                true = replay_stops(q, r) @ a
                for family, theta in models.items():
                    pred = level*recurrent(family, theta, q[:, None]/6)[:, 0]
                    error = abs(pred-true)
                    scores.append(dict(d=n, seed=seed, model=family, protocol=kind,
                                       rmse=float(np.sqrt(np.mean(error**2))),
                                       maximum=float(error.max()), terminal=float(error[-1])))
                if seed == SEEDS[0]:
                    if kind.startswith("pause"):
                        k = len(q)-1
                        geo = .9**np.arange(k+1)
                        checks.append(dict(d=n, k=k, level=level, actual=float(abs(true-level*geo).max()),
                                           bound=level*(1-.9**k)/(1+.9**k),
                                           calibrated=level*(1-.9**k), persistent=float(abs(true-level).max())))
                    if kind == "nested":
                        # Best affine readout for every member of a threshold grid.
                        grid = np.linspace(.1, 8., 80)
                        H = replay_stops(q, grid)
                        pred = []
                        for h in H.T:
                            F = np.column_stack((h, np.ones_like(h)))
                            pred.append(float(abs(F @ np.linalg.lstsq(F, true, rcond=None)[0]-true).max()))
                        checks.append(dict(d=n, trace=true.tolist(), static_floor=float(abs(true[1]-true[3])/2),
                                           grid_best_max=min(pred), threshold_floor=float(min(a[0]*(4-2)/4, a[1:].sum()*(6-4)/2))))
    # Exact firstPause predicate evaluated as rational integer comparisons.
    # B=r, desired margin r/2, rho=9/10.
    k = 0
    while 2*9**k > 10**k:
        k += 1
    return dict(fits=runs, scores=scores, controls=checks, first_half_pause=k)

def metrics(y, pred, scale):
    err = pred[N:]-y[N:]
    mse = np.mean(err**2)
    var = np.var(y[N:])
    require(var > 0 and scale > 0 and np.isfinite(mse), "BLOCKED_SCORE_DOMAIN")
    return dict(vr=float(1-mse/var), nrmse=float(np.sqrt(mse)/scale),
                rmse=float(np.sqrt(mse)), terminal=float(err[-1]),
                mean_increment=float(np.mean(np.diff(err))),
                rms_increment=float(np.sqrt(np.mean(np.diff(err)**2))))


def read_mat(z, name):
    mat = loadmat(io.BytesIO(z.read(name)), variable_names=["vir", "qm"])
    u, y = [np.asarray(mat[key], dtype=np.float64).ravel() for key in ("vir", "qm")]
    require(len(u) == len(y) > N and np.isfinite([u, y]).all(), "BLOCKED_EMPS_SCHEMA")
    return u, y


def fixture_zip(u, x):
    # Fixed ZIP and MATLAB headers so that the fixture is fully reproducible.
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        mat = io.BytesIO()
        savemat(mat, dict(vir=u[:, None], qm=x[:, None]))
        raw = b"MATLAB 5.0 MAT-file, synthetic_integrator_dry_run".ljust(116) + mat.getvalue()[116:]
        z.writestr(zipfile.ZipInfo("DATA_EMPS.mat"), raw)
        # Not a MATLAB file. An erroneous pre-admission read must fail.
        z.writestr(zipfile.ZipInfo("DATA_EMPS_PULSES.mat"), b"SEALED")
    return buf.getvalue()


def admission(scores, historical):
    return bool(scores and historical and all(s["vr"] > .50 for s in scores)
                and all(vr > 50. for _, vr in historical.values()))


def forecast(P, inputs, observations, inject=False):
    # Check counterfactual invariance before scoring. The inference function
    # receives a detached prefix. Negative control deliberately reads y[t+1].
    def run(obs):
        pred, cert = predict(P, inputs, obs[:N].copy())
        if inject:
            pred[N:-1] += obs[N+1:]
        return pred, cert
    pred, cert = run(observations)
    other = observations.copy()
    other[N:] += 999.
    require(np.array_equal(pred, run(other)[0]), "BLOCKED_VETA1_FUTURE_LEAK")
    return pred, cert


def archive_trial(raw, dry=False):
    digest = sha(raw)
    if not dry:
        require(digest == EMPS_SHA, "BLOCKED_EXTERNAL_DATA_SHA256")
    scores, models = [], []
    with zipfile.ZipFile(io.BytesIO(raw)) as z:
        u, x = read_mat(z, "DATA_EMPS.mat")
        require(len(x) >= 24841, "BLOCKED_EMPS_SCHEMA")
        train, val = slice(18000, 21500), slice(21500, 24841)
        scale = np.std(x[train])
        for seed in SEEDS:
            for mode in ("M4", "random"):
                P, info = fit_m3(u[train], x[train], seed, mode)
                pred, cert = forecast(P, u[val], x[val])
                scores.append(dict(seed=seed, mode=mode, **metrics(x[val], pred, scale),
                                   **info, **cert))
                models.append(P)
        passed = all(s["structured_available"] for s in scores) and admission(scores, HISTORICAL)
        pulses = []
        if passed and not dry:
            up, xp = read_mat(z, "DATA_EMPS_PULSES.mat")
            for P, row in zip(models, scores):
                yp, _ = forecast(P, up, xp)
                pulses.append(dict(seed=row["seed"], mode=row["mode"], **metrics(xp, yp, scale)))
    return dict(label=DRY if dry else REAL, sha256=digest, scores=scores, **m3_cost(3),
                historical_integrated_nrmse_vr_percent=HISTORICAL,
                scope="NO_POSITION_INTEGRATOR_CERTIFIED",
                historical_failures=[k for k, (_, vr) in HISTORICAL.items() if vr <= 50],
                gate="ADMITTED" if passed else "BLOCKED_EMPS_IN_DISTRIBUTION",
                pulses_opened=bool(pulses), pulse_scores=pulses)


def emps(path):
    if path is None:
        u, x, audit = dry_fixture()
        result = archive_trial(fixture_zip(u, x), dry=True)
        result.update(emps_external_status="DEFERRED_EXTERNAL_ARCHIVE_NOT_MOUNTED",
                      fixture_peak_residual_excess_lyapunov=audit)
        return result
    require(path.is_file(), "BLOCKED_EMPS_ARCHIVE_NOT_FOUND")
    result = archive_trial(path.read_bytes())
    result["emps_external_status"] = result["gate"]
    return result


def sma(path):
    if path is None:
        return {"status": "NOT_REQUESTED_OFFLINE"}
    raw = path.read_bytes()
    require(sha(raw) == SMA_SHA, "BLOCKED_EXTERNAL_DATA_SHA256")
    strain, stress = np.loadtxt(io.BytesIO(raw), delimiter=",", skiprows=1).T
    n = int(.7*len(stress))
    widths = np.ptp(strain[:n])*np.array([.05, .2, .5])
    S = replay_stops(np.diff(strain, prepend=strain[0]), widths)
    X = np.column_stack((np.ones(len(strain)), strain, S))
    report = {}
    for family, count in (("affine", 2), ("affine_PI", 5)):
        coef = np.linalg.lstsq(X[:n, :count], stress[:n], rcond=None)[0]
        err = X[n:, :count] @ coef-stress[n:]
        report[family] = dict(rmse=float(np.sqrt(np.mean(err**2))),
                              vr=float(1-np.mean(err**2)/np.var(stress[n:])),
                              coefficients=coef.tolist(),
                              block_rmse=[float(np.sqrt(np.mean(z**2))) for z in np.array_split(err, 5)])
    return dict(label=REAL, sha256=SMA_SHA, n=len(strain), split=n,
                widths=widths.tolist(), scores=report, acquisition_count=1)


def negative(mode):
    if mode == "params":
        budget(129, 1)
    elif mode == "ops":
        budget(1, 1025)
    else:
        P = Plant(np.array([.25]), np.array([-.5 if mode == "alpha" else .5]), .2)
        if mode == "prox":
            advance(P, (0., 0., np.array([0.])), .2, corrupt=True)
        else:
            forecast(P, np.zeros(50), np.arange(50.)/50, inject=True)
    raise AssertionError("negative control escaped")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--emps-zip", type=Path)
    parser.add_argument("--sma-file", type=Path)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--negative", choices=("params", "ops", "alpha", "prox", "future"))
    args = parser.parse_args()
    if args.negative:
        negative(args.negative)
    path = args.emps_zip
    if args.dry_run:
        require(path is None, "BLOCKED_CONFLICTING_SOURCES")
    elif path is None and os.environ.get("QICN_EMPS_DATA_DIR"):
        path = Path(os.environ["QICN_EMPS_DATA_DIR"])/"EMPS.zip"
    external = sma(args.sma_file)
    result = dict(policy=POLICY, external_support_certified=False, human_review_signed=False,
                  external_holdout_used=False, emps=emps(path), label="internal_synthetic_controlled_experiment",
                  noise=noise_experiment(), multirate=multirate(), gradients=derivative_errors(),
                  sma=external)
    print(json.dumps(result, sort_keys=True, allow_nan=False, separators=(",", ":")))


if __name__ == "__main__":
    try:
        main()
    except Blocked as err:
        print(str(err))
        sys.exit(2)
