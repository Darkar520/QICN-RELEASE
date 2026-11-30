"""End-to-end negative control suite for Subfase B (Camino A2) and Subfase C (Hysteresis).

This dedicated module preserves 100% byte-for-byte SHA-256 parity of the frozen
campaign runners (`verify_camino_a2.py`, `verify_hysteresis.py`, and their imported
modules) with respect to `B-run/*/freeze.json` and `C-run/*/freeze.json`, while
replacing the original tautological `--control` stubs with genuine end-to-end
negative controls invoking the real production functions on perturbed inputs in
isolated output directories outside the repository.

Required Python environment: see `scripts/paso4b/requirements-camino2.txt`
(`numpy`, `scipy`, `jax` with 64-bit CPU mode) for `verify:camino2`,
`verify:camino-a2`, `verify:hysteresis`, and `verify:camino2:controls`.
"""
import argparse
from dataclasses import asdict, dataclass
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import types
import zipfile

os.environ["OPENBLAS_NUM_THREADS"] = "1"
sys.dont_write_bytecode = True

HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parents[2]
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

try:
    import numpy as np
    from scipy.io import savemat
    import jax  # noqa: F401
except ImportError as exc:
    print(
        f"BLOCKED_PYTHON_ENV missing dependency ({exc}); "
        "install scripts/paso4b/requirements-camino2.txt in an isolated venv",
        file=sys.stderr,
    )
    raise SystemExit(2)

import campaign_hysteresis_data as hyst_data
import campaign_hysteresis_models as hyst_models
import campaign_recurrent as recurrent
import campaign_residual as residual_model
from run_retrospective_memory_rival_4a import Block, file_sha, write_json
from trained_closed_loop_rivals import BUDGET, Blocked, Plant, assert_partition, require
import verify_camino_a2 as a2
import verify_hysteresis as hyst

FLAGS = {"external_support_certified": False, "external_holdout_used": False}


@dataclass(frozen=True)
class OverOpsStopPlantSpec(hyst_models.StopPlantSpec):
    """Perturbed 128-parameter StopPlantSpec exceeding untouched OPS_BUDGET=1024."""

    extra_ops_per_step: int = 820

    @property
    def ops_per_step(self):
        return super().ops_per_step + self.extra_ops_per_step


CONTROLS = {
    "a2_budget": {
        "subphase": "B",
        "original_name": "budget",
        "expected_verdict": "BLOCKED_MEMORY_RIVAL_BUDGET",
        "production_targets": [
            "campaign_recurrent.design",
            "verify_camino_a2.prepare (line 170 residual budget guard)",
        ],
    },
    "a2_leak": {
        "subphase": "B",
        "original_name": "leak",
        "expected_verdict": "BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING",
        "production_targets": [
            "trained_closed_loop_rivals.assert_partition (via run_camino_a_trained_rivals_4a.roster)",
            "verify_camino_a2.score (full Track 1 + Track 2 future-y[n:] mutation invariance)",
            "verify_camino_a2.score (line 293 holdout roster guard)",
        ],
    },
    "a2_steps": {
        "subphase": "B",
        "original_name": "steps",
        "expected_verdict": "BLOCKED_INSUFFICIENT_EFFECTIVE_OPTIMIZATION",
        "production_targets": [
            "campaign_recurrent.fit_seed (real 12-step L-BFGS-B stall)",
            "verify_camino_a2.prepare (line 187 effective_optimization_met gate)",
        ],
    },
    "a2_adjoint": {
        "subphase": "B",
        "original_name": "adjoint",
        "expected_verdict": "BLOCKED_ADJOINT",
        "production_targets": [
            "campaign_recurrent.check_gradient (gru/leaky/narx positive + perturbed rejection)",
            "campaign_hysteresis_models.check_stop_plant_gradient (QICN_stop/LINEAR_SS positive + perturbed rejection)",
            "campaign_residual.check_gradient (R1/R2/R3 positive + perturbed rejection)",
        ],
    },
    "a2_replay": {
        "subphase": "B",
        "original_name": "replay",
        "expected_verdict": "BLOCKED_CAMINO_A2_REPLAY",
        "production_targets": [
            "verify_camino_a2.prepare (line 183-184 cached seed inputs/spec/adjoint_error checks)",
            "verify_camino_a2.score (line 318 block-00.json replay tamper via persist)",
            "verify_camino_a2.score (line 290 freeze_sha256 tamper check)",
        ],
    },
    "hyst_budget": {
        "subphase": "C",
        "original_name": "budget",
        "expected_verdict": "BLOCKED_HYSTERESIS_BUDGET",
        "production_targets": [
            "campaign_hysteresis_models.make_specs",
            "verify_hysteresis.prepare (line 172 untouched TRAINABLE_BUDGET=128 gate on R_gru & QICN_stop)",
        ],
    },
    "hyst_ops": {
        "subphase": "C",
        "original_name": "ops",
        "expected_verdict": "BLOCKED_HYSTERESIS_OPS_BUDGET",
        "production_targets": [
            "campaign_hysteresis_models.make_specs (ops ceiling)",
            "verify_hysteresis.prepare (line 173 untouched OPS_BUDGET=1024 gate with 128-param/1025-ops spec)",
        ],
    },
    "hyst_sha256": {
        "subphase": "C",
        "original_name": "sha256",
        "expected_verdict": "BLOCKED_EXTERNAL_DATA_SHA256",
        "production_targets": [
            "campaign_hysteresis_data.load",
            "verify_hysteresis.prepare (line 111 load_benchmark SHA-256 gate against real frozen digest)",
        ],
    },
    "hyst_label": {
        "subphase": "C",
        "original_name": "label",
        "expected_verdict": "BLOCKED_SIMULATOR_MIXED_WITH_HARDWARE",
        "production_targets": [
            "verify_hysteresis.main (line 364 hardware/simulator disjointness guard + no mixed scores.json emitted)",
        ],
    },
    "hyst_replay": {
        "subphase": "C",
        "original_name": "replay",
        "expected_verdict": "BLOCKED_HYSTERESIS_REPLAY",
        "production_targets": [
            "verify_hysteresis.prepare (line 190 cached seed inputs/spec/adjoint_error checks)",
            "verify_hysteresis.score (future-y[N:] mutation invariance + line 279 scored-00.json tamper via persist)",
            "verify_hysteresis.score (line 234 freeze_sha256 tamper check)",
        ],
    },
}


def expect_blocked(fn, expected_prefix, label):
    try:
        fn()
    except Blocked as err:
        if err.reason == expected_prefix:
            return f"{err.reason} {err.detail}"
        raise RuntimeError(f"{label}: expected {expected_prefix}, got Blocked({err.reason!r})") from err
    except ValueError as err:
        text = str(err).strip()
        token = text.split()[0] if text else ""
        if token == expected_prefix:
            return text
        raise RuntimeError(f"{label}: expected {expected_prefix}, got ValueError({text!r})") from err
    raise RuntimeError(f"{label}: negative control was erroneously accepted")


def synthetic_plant_dict(nx, q=1, p=3, seed=17):
    rng = np.random.default_rng(seed)
    a = np.diag(np.linspace(0.35, 0.72, nx))
    b = rng.normal(0.0, 0.25, (nx, q))
    c = rng.normal(0.0, 0.25, (p, nx))
    d = rng.normal(0.0, 0.05, (p, q))
    return {
        "A": a,
        "B": b,
        "C": c,
        "D": d,
        "contraction": {"strictly_contractive": True, "q_lyapunov": 0.75},
    }


def install_synthetic_gvt_env(case_dir, nx_total=4, n_per=540, n_init=8):
    """Create a self-contained synthetic GVT archive + in-memory 4A module stubs."""
    data_dir = case_dir / "data"
    zip_path = data_dir / "f16-gvt" / "F16GVT_Files.zip"
    zip_path.parent.mkdir(parents=True, exist_ok=True)
    train_files = [
        "F16Data_FullMSine_Level1.csv",
        "F16Data_FullMSine_Level3.csv",
        "F16Data_FullMSine_Level5.csv",
        "F16Data_FullMSine_Level7.csv",
    ]
    blind_files = [
        (f"GVT_TEST_{i:02d}", f"test_{i}.csv", "multisine", "mid")
        for i in range(6)
    ]
    with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for idx, fname in enumerate(train_files):
            zf.writestr(f"F16GVT/BenchmarkData/{fname}", f"synthetic_level={idx}\n")

    plant_raw = synthetic_plant_dict(nx_total, q=1, p=3, seed=41)

    def sim_ss_batch(A, B, C, D, u, x0):
        t_len, batch, _ = u.shape
        x = np.asarray(x0, dtype=np.float64).copy()
        out = np.empty((t_len, batch, C.shape[0]), dtype=np.float64)
        for t in range(t_len):
            out[t] = x @ C.T + u[t] @ D.T
            x = x @ A.T + u[t] @ B.T
        return out

    def load_f16_csv(path):
        idx = train_files.index(Path(path).name)
        file_rng = np.random.default_rng(42 + idx)
        total = 9 * n_per
        t = np.arange(total, dtype=np.float64)
        amp = 0.5 + 0.25 * idx
        u = amp * (np.sin(2.0 * np.pi * t / 37.0) + 0.4 * np.cos(2.0 * np.pi * t / 19.0))
        u = u[:, None] + file_rng.normal(0.0, 0.03, (total, 1))
        y = sim_ss_batch(
            plant_raw["A"], plant_raw["B"], plant_raw["C"], plant_raw["D"],
            u[:, None, :], np.zeros((1, nx_total)),
        )[:, 0, :] + 0.05 * np.tanh(u) * np.array([[1.0, -0.7, 0.5]])
        return u.astype(np.float64), y.astype(np.float64)

    gvt_mod = types.ModuleType("run_paso4a_f16_gvt")
    gvt_mod.TRAIN_MSINE_FILES = train_files
    gvt_mod.BLIND_TEST_FILES = blind_files
    gvt_mod.N_PER = n_per
    gvt_mod.N_INIT = n_init
    gvt_mod.EXC_BINS = np.arange(1, 5)
    gvt_mod.FREQS_RAD = np.linspace(0.1, 0.8, 4)
    gvt_mod.FROZEN_CONFIG = {
        "q_subspace": 6,
        "nx_total": nx_total,
        "lure_radii_y": [0.2, 0.6],
        "lure_gamma_env": 0.1,
        "lure_lam_rel": 1e-3,
        "lure_env_clip": 4.0,
        "arx_na": 2,
        "arx_nb": 2,
        "arx_lam_rel": 1e-3,
    }
    gvt_mod.load_f16_csv = load_f16_csv
    gvt_mod.compute_train_noise_floor = lambda _dir: {"mean_nrmse_floor": 1e-3}

    core_mod = types.ModuleType("paso4a_core")
    core_mod.lure_feedback_features_seq = lambda *args, **kwargs: None
    core_mod.estimate_bla_frf = lambda u, y, exc_bins, weights=None: np.zeros((10, 3, 1))
    core_mod.fd_subspace_realize = lambda resp, freqs, q, nx: synthetic_plant_dict(nx, q=1, p=3, seed=41)
    core_mod.fit_qicn_lure_feedback = lambda plant, U, Y, n_init, radii_y, gamma_env, lam_rel, env_clip: {
        "K_fb": np.zeros((3 * (6 + len(radii_y)), 1), dtype=np.float64),
        "radii_y": list(radii_y),
        "gamma_env": float(gamma_env),
        "env_clip": float(env_clip),
        "y_scale": float(np.std(Y)),
    }
    core_mod.fit_arx_mimo = lambda u, y, na, nb, t_start, lam_rel: {
        "W": np.zeros((3 * na + 1 * (nb + 1) + 1, 3), dtype=np.float64),
    }
    core_mod.fit_x0_batch = lambda A, B, C, D, u_pre, y_pre: np.zeros((u_pre.shape[1], A.shape[0]), dtype=np.float64)
    core_mod.sim_ss_batch = sim_ss_batch
    core_mod.rollout_qicn_lure_closed_loop = lambda plant, fit, u, init, n_init: (
        sim_ss_batch(plant["A"], plant["B"], plant["C"], plant["D"], u, np.zeros((u.shape[1], plant["A"].shape[0]))),
        True,
    )
    core_mod.rollout_arx_mimo = lambda arx, u_i, init_i, n_init: np.zeros((len(u_i), 3), dtype=np.float64)

    sys.modules["run_paso4a_f16_gvt"] = gvt_mod
    sys.modules["paso4a_core"] = core_mod
    return data_dir


def make_synthetic_seed_row(spec_dict, weights, seed, inputs_digest, adjoint_error=1e-12, effective_met=True):
    return {
        "weights": np.asarray(weights, dtype=np.float64).tolist(),
        "seed": int(seed),
        "validation_mse": 0.25,
        "accepted_steps": 250 if effective_met else 12,
        "minimum_steps_met": bool(effective_met),
        "converged_exact": False,
        "effective_optimization_met": bool(effective_met),
        "stagnated_early": not effective_met,
        "initial_loss": 0.8,
        "final_loss": 0.25,
        "initial_grad_norm": 1.0,
        "final_grad_norm": 1e-3,
        "movement": 0.5,
        "status": "synthetic-fixture",
        "converged": False,
        "curve": [],
        "inputs": inputs_digest,
        "spec": spec_dict,
        "adjoint_error": float(adjoint_error),
        **FLAGS,
    }


def probe_a2_inputs_digest(data_dir, root):
    """Run real `verify_camino_a2.prepare` once with a sentinel seed to obtain authentic `training-inputs.json`."""
    out = root / "gvt"
    out.mkdir(parents=True, exist_ok=True)
    probe_file = out / "R_gru_full-seed-101.json"
    probe_file.write_text(json.dumps({"inputs": "probe-mismatch", "spec": {}, "adjoint_error": 1e-12}), encoding="utf-8")
    expect_blocked(
        lambda: a2.prepare("gvt", data_dir, root, root, {"synthetic": True}),
        "BLOCKED_CAMINO_A2_REPLAY",
        "probe_a2_inputs_digest",
    )
    probe_file.unlink()
    return file_sha(out / "training-inputs.json")


def build_a2_score_fixture(plant, n_init=8, seed=77):
    """Build an authentic 6-block GVT scoring context with all Track 1 + Track 2 models."""
    models = {}
    for fam in a2.FAMILIES:
        spec = recurrent.design(fam, 1, 3, BUDGET["gvt"], 2)
        w = recurrent.initial(spec, 101)
        models[f"R_{fam}_full"] = {
            "spec": asdict(spec),
            "weights": w.tolist(),
            "residual": False,
            "track": "Track_2_autonomous",
            "effective_parameters": int(spec.size + spec.overhead),
            "state_dim": int(spec.state_dim),
            "ops_per_step": int(spec.ops_per_step),
            "selected_seed": 101,
        }
    for fam in ("R1", "R2", "R3"):
        shape, w = residual_model.layout("gvt", fam, plant, 101)
        width = len(residual_model.unpack(shape, w)["V"]) // (3 if fam == "R3" else 1)
        cost_info = residual_model.cost(fam, plant, width)
        models[f"R_{fam}_residual"] = {
            "spec": {"archived_input_port": fam, "width": width},
            "weights": w.tolist(),
            "residual": True,
            "track": "Track_1_residual",
            "effective_parameters": int(2 + sum(getattr(plant, k).size for k in ("a", "b", "c", "d")) + len(w)),
            "state_dim": int(cost_info["state_dim"]),
            "ops_per_step": int(cost_info["ops_per_step"]),
            "selected_seed": 101,
        }

    rng = np.random.default_rng(seed)
    tests = [f"GVT_EXPECTED_{i:02d}" for i in range(6)]
    strata = {tid: ("low_mid" if i < 2 else "mid" if i < 4 else "high") for i, tid in enumerate(tests)}
    blocks_clean = []
    for i, tid in enumerate(tests):
        subset = "multisine" if i < 3 else "sinesweep"
        u = rng.normal(0.0, 0.3, (40, 1, 1))
        y = rng.normal(0.0, 0.3, (40, 1, 3))
        blocks_clean.append(Block(tid, subset, u, y))

    def refs(drive, pre):
        # Reference predictor depends strictly on drive and prefix (never on future y).
        base = np.repeat(np.mean(pre, axis=0, keepdims=True), len(drive), axis=0)
        qicn = base + 0.05 * np.repeat(drive, 3, axis=-1)
        return {"QICN": qicn, "MEAN": base}

    return models, refs, tests, strata, blocks_clean


def write_synthetic_emps_zip(data_dir, tamper=False):
    data_dir.mkdir(parents=True, exist_ok=True)
    path = data_dir / "EMPS.zip"
    rng = np.random.default_rng(1001)
    n = 24841
    t = np.arange(n, dtype=np.float64)
    vir = np.sin(2.0 * np.pi * t / 400.0) + 0.3 * np.cos(2.0 * np.pi * t / 113.0)
    qm = np.zeros(n, dtype=np.float64)
    for k in range(1, n):
        qm[k] = 0.92 * qm[k - 1] + 0.08 * np.tanh(vir[k]) + rng.normal(0.0, 0.005)
    buf_tr = io.BytesIO()
    savemat(buf_tr, {"vir": vir[:, None], "qm": qm[:, None]})
    buf_te = io.BytesIO()
    savemat(buf_te, {"vir": vir[:1200, None], "qm": qm[:1200, None]})
    with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        zf.writestr("DATA_EMPS.mat", buf_tr.getvalue())
        zf.writestr("DATA_EMPS_PULSES.mat", buf_te.getvalue())
        if tamper:
            zf.writestr("TAMPERED.txt", "corrupted archive payload")
    return path


def write_synthetic_boucwen_zip(data_dir):
    data_dir.mkdir(parents=True, exist_ok=True)
    path = data_dir / "BoucWenFiles.zip"
    rng = np.random.default_rng(2002)
    prefix = "BoucWenFiles/Test signals/Validation signals/"

    def make_pair(n, period):
        t = np.arange(n, dtype=np.float64)
        u = np.sin(2.0 * np.pi * t / period) + 0.25 * np.cos(2.0 * np.pi * t / (period * 0.37))
        y = np.zeros(n, dtype=np.float64)
        for k in range(1, n):
            y[k] = 0.88 * y[k - 1] + 0.12 * np.tanh(u[k]) + rng.normal(0.0, 0.004)
        return u[:, None], y[:, None]

    u_m, y_m = make_pair(2400, 91.0)
    u_s, y_s = make_pair(900, 67.0)
    with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for name, arr in (
            ("uval_multisine", u_m),
            ("yval_multisine", y_m),
            ("uval_sinesweep", u_s),
            ("yval_sinesweep", y_s),
        ):
            buf = io.BytesIO()
            savemat(buf, {name: arr})
            zf.writestr(f"{prefix}{name}.mat", buf.getvalue())
    return path


def register_fixture_archive(case, path):
    digest_hex = hyst_data.digest(path)
    hyst_data.FILES[case] = (path.name, digest_hex)
    hyst.FILES[case] = (path.name, digest_hex)
    return digest_hex


def seed_hyst_case(case, data_dir, root, specs, adjoints):
    """Run real `verify_hysteresis.prepare` once with a sentinel seed to get authentic `training-inputs.json`,
    then populate valid seed JSONs matching that exact inputs digest."""
    out = root / case
    out.mkdir(parents=True, exist_ok=True)
    probe = out / "QICN_stop-seed-101.json"
    probe.write_text(json.dumps({"inputs": "probe-mismatch", "spec": {}, "adjoint_error": 1e-12}), encoding="utf-8")
    expect_blocked(
        lambda: hyst.prepare(case, data_dir, root, specs, adjoints),
        "BLOCKED_HYSTERESIS_REPLAY",
        f"probe_hyst_{case}",
    )
    probe.unlink()
    inputs_sha = file_sha(out / "training-inputs.json")
    for name, spec in specs.items():
        desc = hyst_models.describe_spec(name, spec)
        for seed in recurrent.SEEDS:
            if isinstance(spec, hyst_models.StopPlantSpec):
                w = hyst_models.init_stop_plant(spec, seed)
            else:
                w = recurrent.initial(spec, seed)
            row = make_synthetic_seed_row(
                desc["spec"], w, seed, inputs_sha, adjoint_error=adjoints[name], effective_met=True
            )
            write_json(out / f"{name}-seed-{seed}.json", row)
    return inputs_sha


# ---------------------------------------------------------------------------
# 10 real end-to-end negative control implementations (5 Subfase B + 5 Subfase C)
# ---------------------------------------------------------------------------

def control_a2_budget(case_dir):
    # 1. Real Track 2 design() guard: budget 24 < minimum h=1 GRU size (50 for q=3, p=3).
    expect_blocked(
        lambda: recurrent.design("gru", 3, 3, 24, 2),
        "BLOCKED_MEMORY_RIVAL_BUDGET",
        "campaign_recurrent.design(over-budget)",
    )
    # 2. Real Track 1 guard inside verify_camino_a2.prepare() line 170:
    #    nx_total=13 gives plant_size=224, so R_R1_residual needs 2 + 224 + 26 = 252 > BUDGET["gvt"]=226.
    data_dir = install_synthetic_gvt_env(case_dir, nx_total=13)
    out_root = case_dir / "out"
    out_root.mkdir(parents=True, exist_ok=True)
    inputs_digest = probe_a2_inputs_digest(data_dir, out_root)
    for fam in a2.FAMILIES:
        spec = recurrent.design(fam, 1, 3, BUDGET["gvt"], 2)
        for seed in recurrent.SEEDS:
            w = recurrent.initial(spec, seed)
            row = make_synthetic_seed_row(asdict(spec), w, seed, inputs_digest, effective_met=True)
            write_json(out_root / "gvt" / f"R_{fam}_full-seed-{seed}.json", row)
    # Must fail inside verify_camino_a2.prepare() at line 170 with BLOCKED_MEMORY_RIVAL_BUDGET.
    a2.prepare("gvt", data_dir, out_root, out_root, {"synthetic": True})


def control_a2_leak(case_dir):
    # 1. Real partition guard via roster() / assert_partition() rejects holdout ID leaked into training.
    expect_blocked(
        lambda: assert_partition(["T1", "T2"], ["T1"], ["T2"], ["T1"]),
        "BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING",
        "assert_partition(holdout-in-train)",
    )
    install_synthetic_gvt_env(case_dir, nx_total=4)
    mod = sys.modules["run_paso4a_f16_gvt"]
    orig_blind = mod.BLIND_TEST_FILES
    try:
        mod.BLIND_TEST_FILES = [
            (f"TRAIN:{mod.TRAIN_MSINE_FILES[0]}:P2", "leak.csv", "multisine", "mid"),
            *orig_blind[1:],
        ]
        expect_blocked(
            lambda: a2.roster("gvt", mod),
            "BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING",
            "roster(train-id-in-blind-test)",
        )
    finally:
        mod.BLIND_TEST_FILES = orig_blind

    # 2. Genuine end-to-end free-rollout invariance THROUGH real verify_camino_a2.score():
    #    Pass full Block(u, y) vs Block(u, y_mutated) where y_mutated[n:] = 999.0 directly into score().
    #    All 6 Track 1 + Track 2 models must produce bit-identical prediction_sha256 despite mutated future y[n:],
    #    while ground-truth NRMSE must jump drastically (proving the mutation genuinely entered score()).
    plant = Plant.prepare(synthetic_plant_dict(4, q=1, p=3, seed=7), sy=1.0, su=1.0, n_init=8)
    models, refs, tests, strata, blocks_clean = build_a2_score_fixture(plant, n_init=8, seed=77)
    blocks_mutated = []
    for blk in blocks_clean:
        y_mut = blk.y.copy()
        y_mut[8:] = -blk.y[8:] + 999.0
        blocks_mutated.append(Block(blk.id, blk.subset, blk.u, y_mut))

    out_clean = case_dir / "score-clean"
    out_mut = case_dir / "score-mutated"
    out_clean.mkdir(parents=True, exist_ok=True)
    out_mut.mkdir(parents=True, exist_ok=True)
    freeze_payload = {"case": "gvt", "sealed": True, **FLAGS}
    a2.persist(out_clean / "freeze.json", freeze_payload)
    a2.persist(out_mut / "freeze.json", freeze_payload)
    seal = file_sha(out_clean / "freeze.json")

    ctx_clean = (plant, models, refs, 8, 1.0, 1.0, lambda: iter(blocks_clean), tests, strata, {})
    ctx_mut = (plant, models, refs, 8, 1.0, 1.0, lambda: iter(blocks_mutated), tests, strata, {})
    res_clean = a2.score("gvt", ctx_clean, out_clean, seal)
    res_mut = a2.score("gvt", ctx_mut, out_mut, seal)

    for idx in range(len(blocks_clean)):
        rec_c = json.loads((out_clean / f"block-{idx:02d}.json").read_bytes())
        rec_m = json.loads((out_mut / f"block-{idx:02d}.json").read_bytes())
        if rec_c["prediction_sha256"] != rec_m["prediction_sha256"]:
            raise RuntimeError(f"Future y[n:] leaked into verify_camino_a2.score predictions on block {idx}")
    if not (res_mut["ranking"]["R_gru_full"] > 100.0 * res_clean["ranking"]["R_gru_full"]):
        raise RuntimeError("Mutated future y[n:] did not affect evaluation NRMSE as expected")

    # 3. Real verify_camino_a2.score() line 293 holdout roster mismatch guard -> exit code 2.
    out_bad = case_dir / "score-tampered-id"
    out_bad.mkdir(parents=True, exist_ok=True)
    a2.persist(out_bad / "freeze.json", freeze_payload)
    bad_blocks = [Block("GVT_TAMPERED_ID", "multisine", blocks_clean[0].u, blocks_clean[0].y), *blocks_clean[1:]]
    ctx_bad = (plant, models, refs, 8, 1.0, 1.0, lambda: iter(bad_blocks), tests, strata, {})
    a2.score("gvt", ctx_bad, out_bad, seal)


def control_a2_steps(case_dir):
    # 1. Run REAL campaign_recurrent.fit_seed with maximum=12 (Camino A early-stall cap) on all 3 seeds.
    data_dir = install_synthetic_gvt_env(case_dir, nx_total=4)
    out_root = case_dir / "out"
    out_root.mkdir(parents=True, exist_ok=True)
    inputs_digest = probe_a2_inputs_digest(data_dir, out_root)
    mod = sys.modules["run_paso4a_f16_gvt"]
    u_list, y_list, _, _ = a2.gvt_split(data_dir / a2.FILES["gvt"], mod, out_root / "gvt")
    _, train_idx, val_idx, _, _ = a2.roster("gvt", mod)
    sy, su = a2.scales([u_list[i] for i in train_idx], [y_list[i] for i in train_idx])
    n = mod.N_INIT
    tr_u, tr_y = a2.fixed_windows(u_list, y_list, train_idx, n, 512, 2)
    va_u, va_y = a2.fixed_windows(u_list, y_list, val_idx, n, 512, 2)
    train_batch = (tr_u / su, tr_y[:n] / sy, tr_y[n:] / sy, np.zeros_like(tr_y))
    val_batch = (va_u / su, va_y[:n] / sy, va_y[n:] / sy, np.zeros_like(va_y))
    spec = recurrent.design("gru", 1, 3, BUDGET["gvt"], 2)
    grad_err = recurrent.check_gradient(spec)
    for seed in recurrent.SEEDS:
        res = recurrent.fit_seed(spec, train_batch, val_batch, seed, minimum=200, maximum=12)
        if res["accepted_steps"] > 12 or res["effective_optimization_met"] or not res["stagnated_early"]:
            raise RuntimeError(f"Expected real 12-step stall to fail qualification, got {res['accepted_steps']} steps")
        write_json(
            out_root / "gvt" / f"R_gru_full-seed-{seed}.json",
            dict(res, adjoint_error=grad_err, inputs=inputs_digest, spec=asdict(spec), **a2.BOUNDARY),
        )
    # 2. Invoke REAL verify_camino_a2.prepare() -> line 187 rejects stalled seeds with code 2.
    a2.prepare("gvt", data_dir, out_root, out_root, {"synthetic": True})


def control_a2_adjoint(case_dir):
    # 1. Real campaign_recurrent.check_gradient: passes unperturbed on ALL 3 Track 2 families,
    #    then rejects +1e-4 analytic gradient bug against numerical finite differences.
    for fam in a2.FAMILIES:
        sp = recurrent.design(fam, 1, 3, BUDGET["gvt"], 2)
        ok_rec = recurrent.check_gradient(sp)
        if not (np.isfinite(ok_rec) and ok_rec < 2e-9):
            raise RuntimeError(f"Unperturbed recurrent adjoint failed for {fam}: {ok_rec}")
    gru_spec = recurrent.design("gru", 1, 3, BUDGET["gvt"], 2)
    orig_loss_grad = recurrent.loss_grad
    try:
        def broken_loss_grad(sp, vec, *args):
            val, g = orig_loss_grad(sp, vec, *args)
            return val, g.at[0].add(1e-4)
        recurrent.loss_grad = broken_loss_grad
        expect_blocked(
            lambda: recurrent.check_gradient(gru_spec),
            "BLOCKED_ADJOINT",
            "campaign_recurrent.check_gradient(perturbed)",
        )
    finally:
        recurrent.loss_grad = orig_loss_grad

    # 2. Real campaign_hysteresis_models.check_stop_plant_gradient: passes unperturbed on QICN_stop
    #    and LINEAR_SS, then rejects +1e-4 analytic gradient bug.
    specs_c = hyst_models.make_specs()
    for name in ("QICN_stop", "LINEAR_SS"):
        ok_stop = hyst_models.check_stop_plant_gradient(specs_c[name])
        if not (np.isfinite(ok_stop) and ok_stop < 2e-9):
            raise RuntimeError(f"Unperturbed stop_plant adjoint failed for {name}: {ok_stop}")
    stop_spec = specs_c["QICN_stop"]
    orig_stop_lg = hyst_models.loss_grad_stop_plant
    try:
        def broken_stop_lg(sp, vec, *args):
            val, g = orig_stop_lg(sp, vec, *args)
            return val, g.at[0].add(1e-4)
        hyst_models.loss_grad_stop_plant = broken_stop_lg
        expect_blocked(
            lambda: hyst_models.check_stop_plant_gradient(stop_spec),
            "BLOCKED_ADJOINT",
            "campaign_hysteresis_models.check_stop_plant_gradient(perturbed)",
        )
    finally:
        hyst_models.loss_grad_stop_plant = orig_stop_lg

    # 3. Real campaign_residual.check_gradient: passes unperturbed on ALL 3 Track 1 families (R1/R2/R3),
    #    then rejects +1e-4 analytic gradient bug against both historical_objective and 4th-order FD.
    plant = Plant.prepare(synthetic_plant_dict(4, q=1, p=3, seed=19), sy=1.0, su=1.0, n_init=4)
    rng = np.random.default_rng(19)
    u = rng.normal(0.0, 0.2, (16, 1, 1))
    y = rng.normal(0.0, 0.2, (16, 1, 3))
    train = (u, y[:4], y[4:])
    r1_shape = r1_vec = None
    for fam in ("R1", "R2", "R3"):
        shape, v = residual_model.layout("gvt", fam, plant, 101)
        ok_res = residual_model.check_gradient(fam, shape, v, plant, train)
        if not (np.isfinite(ok_res) and ok_res < 2e-9):
            raise RuntimeError(f"Unperturbed residual adjoint failed for {fam}: {ok_res}")
        if fam == "R1":
            r1_shape, r1_vec = shape, v
    orig_res_grad = residual_model.gradient
    try:
        def broken_res_grad(family, shp, vec, sys_m, *args):
            val, g = orig_res_grad(family, shp, vec, sys_m, *args)
            return val, g.at[0].add(1e-4)
        residual_model.gradient = broken_res_grad
        # Propagate real ValueError("BLOCKED_ADJOINT R1 ...") to CLI exit code 2.
        residual_model.check_gradient("R1", r1_shape, r1_vec, plant, train)
    finally:
        residual_model.gradient = orig_res_grad


def control_a2_replay(case_dir):
    # 1. Real verify_camino_a2.prepare() lines 183-184: reject tampered inputs, spec, and bad adjoint_error.
    data_dir = install_synthetic_gvt_env(case_dir, nx_total=4)
    prep_root = case_dir / "prep"
    prep_root.mkdir(parents=True, exist_ok=True)
    inputs_digest = probe_a2_inputs_digest(data_dir, prep_root)  # tests mismatched `inputs`
    spec = recurrent.design("gru", 1, 3, BUDGET["gvt"], 2)
    w = recurrent.initial(spec, 101)
    bad_spec = dict(asdict(spec), width=spec.width + 1)
    seed_101 = prep_root / "gvt" / "R_gru_full-seed-101.json"
    seed_101.write_text(
        json.dumps(make_synthetic_seed_row(bad_spec, w, 101, inputs_digest, adjoint_error=1e-12), sort_keys=True) + "\n",
        encoding="utf-8",
    )
    expect_blocked(
        lambda: a2.prepare("gvt", data_dir, prep_root, prep_root, {"synthetic": True}),
        "BLOCKED_CAMINO_A2_REPLAY",
        "verify_camino_a2.prepare(tampered-spec)",
    )
    seed_101.write_text(
        json.dumps(make_synthetic_seed_row(asdict(spec), w, 101, inputs_digest, adjoint_error=1e-4), sort_keys=True) + "\n",
        encoding="utf-8",
    )
    expect_blocked(
        lambda: a2.prepare("gvt", data_dir, prep_root, prep_root, {"synthetic": True}),
        "BLOCKED_CAMINO_A2_REPLAY",
        "verify_camino_a2.prepare(bad-adjoint-error)",
    )

    # 2. Real verify_camino_a2.score() line 318: authentic pass 1 + clean replay pass 2 + tampered block-00.json!
    out = case_dir / "score"
    out.mkdir(parents=True, exist_ok=True)
    plant = Plant.prepare(synthetic_plant_dict(4, q=1, p=3, seed=5), sy=1.0, su=1.0, n_init=8)
    models, refs, tests, strata, blocks = build_a2_score_fixture(plant, n_init=8, seed=88)
    a2.persist(out / "freeze.json", {"case": "gvt", "weights": [0.1, 0.2], **FLAGS})
    seal = file_sha(out / "freeze.json")
    ctx = (plant, models, refs, 8, 1.0, 1.0, lambda: iter(blocks), tests, strata, {})
    a2.score("gvt", ctx, out, seal)  # pass 1 writes block-00..05.json
    a2.score("gvt", ctx, out, seal)  # pass 2 verifies identical replay
    blk0_path = out / "block-00.json"
    blk0 = json.loads(blk0_path.read_bytes())
    blk0["metrics"]["R_gru_full"]["nrmse"] += 1e-3
    blk0_path.write_text(json.dumps(blk0, sort_keys=True) + "\n", encoding="utf-8")
    expect_blocked(
        lambda: a2.score("gvt", ctx, out, seal),
        "BLOCKED_CAMINO_A2_REPLAY",
        "verify_camino_a2.score(tampered-block-00)",
    )

    # 3. Real verify_camino_a2.score() line 290: freeze.json modified after sealing -> exit code 2.
    (out / "freeze.json").write_text(
        json.dumps({"case": "gvt", "weights": [0.1, 0.200001], **FLAGS}) + "\n",
        encoding="utf-8",
    )
    a2.score("gvt", ctx, out, seal)


def control_hyst_budget(case_dir):
    # 1. Real campaign_hysteresis_models.make_specs() rejects over-budget trainable ceiling.
    orig_budget = hyst_models.TRAINABLE_BUDGET
    try:
        hyst_models.TRAINABLE_BUDGET = 64
        expect_blocked(
            hyst_models.make_specs,
            "BLOCKED_HYSTERESIS_BUDGET",
            "campaign_hysteresis_models.make_specs(over-budget)",
        )
    finally:
        hyst_models.TRAINABLE_BUDGET = orig_budget

    # 2. Real verify_hysteresis.prepare() line 172 (untouched TRAINABLE_BUDGET=128) rejects
    #    over-budget recurrent protagonist R_gru (width=5 -> 142 > 128 params, 350 <= 1024 ops).
    data_dir = case_dir / "data"
    out_root = case_dir / "out"
    out_root.mkdir(parents=True, exist_ok=True)
    emps_zip = write_synthetic_emps_zip(data_dir)
    register_fixture_archive("EMPS", emps_zip)
    specs_gru = hyst_models.make_specs()
    specs_gru["R_gru"] = recurrent.Design("gru", 1, 1, 5, 150, 0, 0)  # 142 > 128
    expect_blocked(
        lambda: hyst.prepare("EMPS", data_dir, out_root, specs_gru, {k: 1e-12 for k in specs_gru}),
        "BLOCKED_HYSTERESIS_BUDGET",
        "verify_hysteresis.prepare(R_gru-142-params)",
    )

    # 3. Real verify_hysteresis.prepare() line 172 (untouched TRAINABLE_BUDGET=128) rejects
    #    QICN_stop with stops=50 (136 > 128 params, 217 <= 1024 ops) -> exit code 2.
    specs_stop = hyst_models.make_specs()
    specs_stop["QICN_stop"] = hyst_models.StopPlantSpec("QICN_stop", blocks=3, stops=50, taps=4)
    hyst.prepare("EMPS", data_dir, out_root, specs_stop, {k: 1e-12 for k in specs_stop})


def control_hyst_ops(case_dir):
    # 1. Real campaign_hysteresis_models.make_specs() rejects ops > OPS_BUDGET while params <= 128.
    orig_models_ops = hyst_models.OPS_BUDGET
    try:
        hyst_models.OPS_BUDGET = 200  # QICN_stop has 128 params <= 128, but 205 ops > 200
        expect_blocked(
            hyst_models.make_specs,
            "BLOCKED_HYSTERESIS_BUDGET",
            "campaign_hysteresis_models.make_specs(ops-exceeded)",
        )
    finally:
        hyst_models.OPS_BUDGET = orig_models_ops

    # 2. Real verify_hysteresis.prepare() line 173 with UNTOUCHED TRAINABLE_BUDGET=128 and OPS_BUDGET=1024:
    #    OverOpsStopPlantSpec has trainable_parameters=128 (passes line 172) and ops_per_step=1025 > 1024 (fails line 173).
    data_dir = case_dir / "data"
    out_root = case_dir / "out"
    out_root.mkdir(parents=True, exist_ok=True)
    emps_zip = write_synthetic_emps_zip(data_dir)
    register_fixture_archive("EMPS", emps_zip)
    specs = hyst_models.make_specs()
    specs["QICN_stop"] = OverOpsStopPlantSpec("QICN_stop", blocks=3, stops=46, taps=4, extra_ops_per_step=820)
    if specs["QICN_stop"].size != 128 or specs["QICN_stop"].ops_per_step != 1025:
        raise RuntimeError("OverOpsStopPlantSpec geometry mismatch")
    hyst.prepare("EMPS", data_dir, out_root, specs, {k: 1e-12 for k in specs})


def control_hyst_sha256(case_dir):
    # Leave hyst_data.FILES completely untouched with real frozen SHA-256 digests!
    data_dir = case_dir / "data"
    out_root = case_dir / "out"
    out_root.mkdir(parents=True, exist_ok=True)
    write_synthetic_emps_zip(data_dir, tamper=True)
    # 1. Direct campaign_hysteresis_data.load() check.
    expect_blocked(
        lambda: hyst_data.load("EMPS", data_dir),
        "BLOCKED_EXTERNAL_DATA_SHA256",
        "campaign_hysteresis_data.load(tampered-zip)",
    )
    # 2. End-to-end verify_hysteresis.prepare() line 111 load_benchmark() check -> exit code 2.
    specs = hyst_models.make_specs()
    hyst.prepare("EMPS", data_dir, out_root, specs, {k: 1e-12 for k in specs})


def control_hyst_label(case_dir):
    # Run REAL verify_hysteresis.main() end-to-end on synthetic EMPS + BoucWen archives,
    # with BoucWen injected into HARDWARE_CASES alongside SIMULATOR_CASES = ("BoucWen",).
    data_dir = case_dir / "data"
    out_root = case_dir / "out"
    out_root.mkdir(parents=True, exist_ok=True)
    register_fixture_archive("EMPS", write_synthetic_emps_zip(data_dir))
    register_fixture_archive("BoucWen", write_synthetic_boucwen_zip(data_dir))
    specs = hyst_models.make_specs()
    adjoints = hyst_models.check_all_gradients(specs)
    hyst.persist(out_root / "adjoints.json", dict(adjoints=adjoints, **FLAGS))
    for case in ("EMPS", "BoucWen"):
        seed_hyst_case(case, data_dir, out_root, specs, adjoints)

    orig_all, orig_hw = hyst.ALL_CASES, hyst.HARDWARE_CASES
    try:
        hyst.ALL_CASES = ("EMPS", "BoucWen")
        hyst.HARDWARE_CASES = ("EMPS", "BoucWen")  # Illegal mixing of simulator into hardware table.
        try:
            hyst.main(out_root, data_dir)
        except Blocked as err:
            if err.reason != "BLOCKED_SIMULATOR_MIXED_WITH_HARDWARE":
                raise
            # Verify the guard genuinely aborted BEFORE emitting a mixed scores.json,
            # and that per-case evidence labels remained strictly separated.
            if (out_root / "scores.json").exists():
                raise RuntimeError("Mixed scores.json was emitted despite BLOCKED_SIMULATOR_MIXED_WITH_HARDWARE")
            emps_lbl = json.loads((out_root / "EMPS" / "scored-00.json").read_bytes())["evidence_label"]
            bw_lbl = json.loads((out_root / "BoucWen" / "scored-00.json").read_bytes())["evidence_label"]
            if emps_lbl != "retrospective_external_benchmark_uncertified" or bw_lbl != "third_party_simulator_uncertified":
                raise RuntimeError(f"Unexpected evidence labels: EMPS={emps_lbl}, BoucWen={bw_lbl}")
            raise
    finally:
        hyst.ALL_CASES, hyst.HARDWARE_CASES = orig_all, orig_hw


def control_hyst_replay(case_dir):
    data_dir = case_dir / "data"
    out_root = case_dir / "out"
    out_root.mkdir(parents=True, exist_ok=True)
    register_fixture_archive("EMPS", write_synthetic_emps_zip(data_dir))
    specs = hyst_models.make_specs()
    adjoints = {k: 1e-12 for k in specs}

    # 1. Real verify_hysteresis.prepare() line 190: rejects mismatched inputs (via seed_hyst_case),
    #    tampered spec, and bad adjoint_error >= 2e-9.
    inputs_sha = seed_hyst_case("EMPS", data_dir, out_root, specs, adjoints)
    seed_path = out_root / "EMPS" / "QICN_stop-seed-101.json"
    orig_seed_bytes = seed_path.read_bytes()
    bad_spec_row = json.loads(orig_seed_bytes)
    bad_spec_row["spec"]["stops"] = 99
    seed_path.write_text(json.dumps(bad_spec_row, sort_keys=True) + "\n", encoding="utf-8")
    expect_blocked(
        lambda: hyst.prepare("EMPS", data_dir, out_root, specs, adjoints),
        "BLOCKED_HYSTERESIS_REPLAY",
        "verify_hysteresis.prepare(tampered-spec)",
    )
    bad_adj_row = json.loads(orig_seed_bytes)
    bad_adj_row["adjoint_error"] = 1e-4
    seed_path.write_text(json.dumps(bad_adj_row, sort_keys=True) + "\n", encoding="utf-8")
    expect_blocked(
        lambda: hyst.prepare("EMPS", data_dir, out_root, specs, adjoints),
        "BLOCKED_HYSTERESIS_REPLAY",
        "verify_hysteresis.prepare(bad-adjoint-error)",
    )
    seed_path.write_bytes(orig_seed_bytes)
    assert json.loads(seed_path.read_bytes())["inputs"] == inputs_sha

    # 2. Real verify_hysteresis.prepare() + score(): clean pass 1 + clean replay pass 2 +
    #    future-y[N:] mutation invariance check + tampered scored-00.json rejection at line 279!
    ctx = hyst.prepare("EMPS", data_dir, out_root, specs, adjoints)
    meta, models, held, ctx_specs = ctx
    freeze_path = out_root / "EMPS" / "freeze.json"
    seal = file_sha(freeze_path)
    res_clean = hyst.score("EMPS", ctx, out_root / "EMPS", seal)
    hyst.score("EMPS", ctx, out_root / "EMPS", seal)  # positive identical replay check

    def mutated_held():
        for rec_id, is_primary, (u_te, y_te) in held():
            y_mut = y_te.copy()
            y_mut[hyst.PREFIX_LEN:] = -y_te[hyst.PREFIX_LEN:] + 999.0
            yield rec_id, is_primary, (u_te, y_mut)

    mut_dir = case_dir / "out-mutated"
    mut_dir.mkdir(parents=True, exist_ok=True)
    shutil.copy2(freeze_path, mut_dir / "freeze.json")
    res_mut = hyst.score("EMPS", (meta, models, mutated_held, ctx_specs), mut_dir, seal)
    rec_clean = json.loads((out_root / "EMPS" / "scored-00.json").read_bytes())
    rec_mut = json.loads((mut_dir / "scored-00.json").read_bytes())
    if rec_clean["prediction_sha256"] != rec_mut["prediction_sha256"]:
        raise RuntimeError("Future y_te[N:] leaked into verify_hysteresis.score predictions")
    if not (res_mut["records"][0]["metrics"]["QICN_stop"]["nrmse"] > 100.0 * res_clean["records"][0]["metrics"]["QICN_stop"]["nrmse"]):
        raise RuntimeError("Mutated future y_te[N:] did not affect EMPS evaluation NRMSE as expected")

    scored_path = out_root / "EMPS" / "scored-00.json"
    tampered_scored = json.loads(scored_path.read_bytes())
    tampered_scored["metrics"]["QICN_stop"]["nrmse"] += 1e-3
    scored_path.write_text(json.dumps(tampered_scored, sort_keys=True) + "\n", encoding="utf-8")
    expect_blocked(
        lambda: hyst.score("EMPS", ctx, out_root / "EMPS", seal),
        "BLOCKED_HYSTERESIS_REPLAY",
        "verify_hysteresis.score(tampered-scored-00)",
    )

    # 3. Real verify_hysteresis.score() line 234: freeze.json modified after sealing -> exit code 2.
    tampered = json.loads(freeze_path.read_bytes())
    tampered["models"]["QICN_stop"]["weights"][0] += 1e-3
    freeze_path.write_text(json.dumps(tampered, sort_keys=True) + "\n", encoding="utf-8")
    hyst.score("EMPS", ctx, out_root / "EMPS", seal)


DISPATCH = {
    "a2_budget": control_a2_budget,
    "a2_leak": control_a2_leak,
    "a2_steps": control_a2_steps,
    "a2_adjoint": control_a2_adjoint,
    "a2_replay": control_a2_replay,
    "hyst_budget": control_hyst_budget,
    "hyst_ops": control_hyst_ops,
    "hyst_sha256": control_hyst_sha256,
    "hyst_label": control_hyst_label,
    "hyst_replay": control_hyst_replay,
}


def validate_output_root(root):
    require(not root.is_relative_to(REPO_ROOT), "BLOCKED_OUTPUT_INSIDE_REPOSITORY")
    require(not root.exists() or root.is_dir(), "BLOCKED_OUTPUT_NOT_DIRECTORY")


def run_control(name, root):
    validate_output_root(root)
    case_dir = root / name
    if case_dir.exists():
        shutil.rmtree(case_dir)
    case_dir.mkdir(parents=True, exist_ok=False)
    DISPATCH[name](case_dir)
    raise RuntimeError(f"negative control {name} exited without raising")


def run_suite(root):
    validate_output_root(root)
    root.mkdir(parents=True, exist_ok=True)
    results = []
    for name, meta in CONTROLS.items():
        expected = meta["expected_verdict"]
        proc = subprocess.run(
            [sys.executable, "-B", __file__, "--control", name, "--output", str(root)],
            capture_output=True,
            text=True,
        )
        stderr_line = proc.stderr.strip().splitlines()[-1] if proc.stderr.strip() else ""
        actual = stderr_line.split()[0] if stderr_line else ""
        require(
            proc.returncode == 2 and actual == expected,
            "BLOCKED_BC_E2E_CONTROL_FAILURE",
            {"control": name, "expected": expected, "code": proc.returncode, "stderr": proc.stderr},
        )
        results.append({
            "control": name,
            "subphase": meta["subphase"],
            "original_name": meta["original_name"],
            "code": proc.returncode,
            "verdict": actual,
            "stderr_raw": stderr_line,
            "production_targets": meta["production_targets"],
        })

    frozen_programs = {
        "subphase_B": a2.programs(),
        "subphase_C": hyst.programs(),
        "control_suite": {Path(__file__).name: file_sha(Path(__file__))},
    }
    summary = {
        "schema": "qicn.camino2-bc-controls-e2e.v1",
        "verdict": "PASS",
        "scope": "end_to_end_real_production_negative_controls_subphase_B_and_C",
        "evidence_label": "synthetic_control_fixture_not_external_evidence",
        "controls_passed": len(results),
        "controls_total": len(CONTROLS),
        "controls": results,
        "frozen_programs_sha256": frozen_programs,
        **FLAGS,
    }
    summary_path = root / "controls-e2e-summary.json"
    if summary_path.exists():
        require(json.loads(summary_path.read_bytes()) == summary, "BLOCKED_CONTROL_REPLAY")
    else:
        write_json(summary_path, summary)
    print(json.dumps(summary, indent=2), flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="End-to-end B/C negative control suite.")
    parser.add_argument(
        "--output",
        type=Path,
        default=Path(os.environ["QICN_CAMINO2_CONTROLS_OUT"]) if os.environ.get("QICN_CAMINO2_CONTROLS_OUT") else None,
        help="Isolated output directory outside the repository.",
    )
    parser.add_argument("--control", choices=list(CONTROLS))
    args = parser.parse_args()
    try:
        require(args.output is not None, "BLOCKED_OUTPUT_REQUIRED")
        target = args.output.resolve()
        if args.control:
            run_control(args.control, target)
        else:
            run_suite(target)
    except Blocked as error:
        print(error.reason, error.detail, file=sys.stderr)
        raise SystemExit(2)
    except ValueError as error:
        text = str(error).strip()
        if text.startswith("BLOCKED_"):
            print(text, file=sys.stderr)
            raise SystemExit(2)
        raise
