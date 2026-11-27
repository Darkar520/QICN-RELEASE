"""Synthetic boundary checks and read-only diagnostics from the Step 4A archive."""

from dataclasses import asdict
from decimal import Decimal
from fractions import Fraction as Q
from hashlib import sha256
from json import loads
from math import fsum, log, sqrt
from pathlib import Path
from random import Random
from subprocess import check_output

from empirical_bernstein import (
    alpha_budget, confirmatory_family, interval, minimum_blocks, power, radii,
    symmetric_two_point,
)
from small_gain import certify

STEP_4A = "0b8bb37ab6c726d59c28f4ab64b0b9d7b590167d"
ROOT = Path(__file__).resolve().parents[3]


def require(condition, label):
    if not condition:
        raise AssertionError(label)


def reject(action, fragment):
    try:
        action()
    except ValueError as exc:
        require(fragment in str(exc), f"wrong rejection: {exc}")
    else:
        raise AssertionError(f"expected rejection: {fragment}")


def double_integrator():
    p, v, a = Q(7), Q(-3), Q(1, 8)
    open_loop = ((1, 1), (0, 1))
    closed_loop = ((0, 1), (0, 0))
    for weights, expected in ((open_loop, False), (closed_loop, True)):
        result = certify(weights, ((0,), (1,)), ((1, 0),), ((0,),), ((0,),))
        require(result["approved"] is expected, "open/closed integrator discrimination")
    z = (p, p + v)
    closed = (p + v, p + v + v - p - 2 * v + a)
    require(closed == (z[1], a), "feedback coordinate conjugacy")
    q, L, E = Q(1, 2), Q(2), Q(1, 8)
    pair = ((Q(1), Q(-2)), (Q(-1), Q(1)))

    def distance(x, y):
        return abs(x[0] - y[0]) + 2 * abs(x[1] - y[1])

    initial = distance(*pair)
    maximum_ratio = Q()
    for n in range(1, 33):
        x, y = pair
        drive = E * (-1) ** n
        pair = ((x[1], drive), (y[1], Q()))
        bound = q ** n * initial + (1 - q ** n) * L * E / (1 - q)
        observed = distance(*pair)
        require(observed <= bound, "incremental integrator inequality")
        maximum_ratio = max(maximum_ratio, observed / bound)
    return {
        "classification": "SYNTHETIC_ANALOGUE",
        "open_eigenvalues": [1, 1],
        "closed_eigenvalues": [0, 0],
        "weighted_contraction": q,
        "input_gain": L,
        "observed_worst_fraction_of_bound": maximum_ratio,
    }


def optimal_transport(p, q, distances):
    """Finite primal W1 via exact successive shortest residual paths."""
    n = len(p)
    source, sink = 2 * n, 2 * n + 1
    flow = [[Q() for _ in range(2 * n + 2)] for _ in range(2 * n + 2)]
    cost = [[Q() for _ in row] for row in flow]

    def add(i, j, capacity, c):
        flow[i][j] = capacity
        cost[i][j], cost[j][i] = c, -c

    for i in range(n):
        add(source, i, p[i], Q())
        add(i + n, sink, q[i], Q())
        for j in range(n):
            add(i, j + n, Q(1), distances[i][j])
    sent = total = Q()
    while sent < 1:
        lengths = [None] * len(flow)
        predecessor = [None] * len(flow)
        lengths[source] = Q()
        for _ in range(len(flow) - 1):
            changed = False
            for i, row in enumerate(flow):
                if lengths[i] is None:
                    continue
                for j, capacity in enumerate(row):
                    if capacity:
                        candidate = lengths[i] + cost[i][j]
                        if lengths[j] is None or candidate < lengths[j]:
                            lengths[j], predecessor[j] = candidate, i
                            changed = True
            if not changed:
                break
        require(predecessor[sink] is not None, "infeasible transport")
        edges = []
        node = sink
        while node != source:
            parent = predecessor[node]
            require(parent is not None and len(edges) < len(flow), "invalid residual path")
            edges.append((parent, node))
            node = parent
        added = min(flow[i][j] for i, j in edges)
        for i, j in edges:
            flow[i][j] -= added
            flow[j][i] += added
        sent += added
        total += added * lengths[sink]
    return total


def oscillator():
    phases, levels = range(4), (-1, 0, 1)
    states = [(phase, level) for phase in phases for level in levels]
    distances = tuple(tuple(
        Q(min((i - j) % 4, (j - i) % 4) + abs(x - y))
        for j, y in states) for i, x in states)

    def markov(eta, radial):
        return [tuple(
            ((1 - eta) * ((i + 1) % 4 == j) + eta / 4)
            * (Q(1, 4) * (x == y) + Q(3, 4) * radial[y])
            for j, y in states) for i, x in states]

    def evolve(law, rows):
        return tuple(sum(pi * row[j] for pi, row in zip(law, rows)) for j in range(len(law)))

    def coefficient(rows):
        return max(optimal_transport(row_i, row_j, distances) / distances[i][j]
                   for i, row_i in enumerate(rows) for j, row_j in enumerate(rows[:i]))

    nu = {-1: Q(1, 8), 0: Q(3, 4), 1: Q(1, 8)}
    drift = {-1: Q(1, 8), 0: Q(5, 8), 1: Q(1, 4)}
    rows, altered = markov(Q(1, 2), nu), markov(Q(1, 2), drift)
    p = tuple(nu[x] / 4 for _, x in states)
    p_alt = tuple(drift[x] / 4 for _, x in states)
    q_W = coefficient(rows)
    require(q_W == Q(1, 2), "phase-refreshed kernel exact W1 coefficient")
    require(evolve(p, rows) == p and evolve(p_alt, altered) == p_alt, "invariant laws")
    defect = max(optimal_transport(x, y, distances) for x, y in zip(rows, altered))
    invariant_gap = optimal_transport(p, p_alt, distances)
    require(invariant_gap == Q(1, 8) and invariant_gap <= defect / (1 - q_W),
            "W1 stationary perturbation")
    deterministic_phase = coefficient(markov(Q(), nu))
    require(deterministic_phase == 1, "deterministic phase noncontraction")
    z, z_other = Q(1), Q(-1)
    for t in range(16):
        perturbation = Q((-1) ** t, 8)
        z, z_other = z / 2 + perturbation, z_other / 2 + perturbation
        require(abs(z - z_other) == Q(2, 2 ** (t + 1)), "transverse contraction")
    return {
        "classification": "SYNTHETIC_ANALOGUE",
        "period": 4,
        "transverse_contraction": Q(1, 2),
        "q_W": q_W,
        "q_W_deterministic_phase": deterministic_phase,
        "row_defect_W1": defect,
        "stationary_W1": invariant_gap,
        "stationary_bound": defect / (1 - q_W),
    }


def synthetic_port_case():
    def realized_plant(order, pole, weight):
        A = tuple(tuple(pole if i == j == 0 else Q(1, 4) if i == j else 0
                        for j in range(order)) for i in range(order))
        # Additional modes are excited and observed through small weights.
        B = tuple((1,) if i == 0 else (Q(1, 100),) for i in range(order))
        C = (tuple(1 if i == 0 else Q(1, 100) for i in range(order)),)
        return certify(A, B, C, ((0,),), ((weight,),), impulse_terms=8)

    permitted = realized_plant(12, Q(1, 2), Q(1, 16))
    excessive = realized_plant(4, Q(1249, 1250), Q(1, 100))
    equality = certify(((0,),), ((1,),), ((1,),), ((-1,),), ((0,),))
    require(permitted["approved"], "stable coupled port rejected")
    require(not excessive["approved"] and excessive["q_power"] == Q(1249, 1250),
            "stable linear plant with excessive feedback accepted")
    require(not equality["approved"] and equality["gain_product_upper"] == 1,
            "strict small-gain margin")
    separation = (Q(-1, 2), Q(1, 2))
    for _ in range(10):
        separation = tuple(min(Q(1), max(Q(-1), s)) for s in separation)
    require(separation == (Q(-1, 2), Q(1, 2)), "memory displacement must persist at rest")
    return {"classification": "SYNTHETIC_ANALOGUE", "permitted": permitted,
            "excessive": excessive, "equality": equality, "memory_persistence": separation}


def statistical_validation():
    alpha = 0.05 / 3
    coverage = []
    for n in (6, 9, 17, 40, 80, 160, 320, 1000):
        for deviation in (0.0, 0.005, 1.0):
            miss_eb, miss_h, high_variance = [], [], []
            for shift, variance, mass in symmetric_two_point(n, deviation):
                eb, h = radii(n, variance, 2.0, alpha)
                if abs(shift) > eb:
                    miss_eb.append(mass)
                if abs(shift) > h:
                    miss_h.append(mass)
                if variance >= 1.0:
                    require(eb >= h, "underestimated high-variance reference radius")
                    high_variance.append(mass)
            eb_probability, h_probability = 1 - fsum(miss_eb), 1 - fsum(miss_h)
            require(min(eb_probability, h_probability) >= 1 - alpha, "coverage")
            coverage.append({
                "n": n, "symmetric_deviation": deviation,
                "eb_coverage": eb_probability, "hoeffding_coverage": h_probability,
                "maximum_variance_neighborhood_mass": fsum(high_variance),
            })

    n_eb, n_h = minimum_blocks(2, 0.005, 0.08, alpha, (0.8,))[0]
    require(4 <= n_h / n_eb <= 8, "predeclared low-variance reduction")
    simulations = []
    trials, n = 20000, 80
    mc_radius = sqrt(log(2 / 0.001) / (2 * trials))
    simulation_rng = Random(271828)
    for deviation in (0.005, 1.0):
        successes = 0
        for _ in range(trials):
            k = simulation_rng.getrandbits(n).bit_count()
            shift = deviation * (2 * k / n - 1)
            variance = (2 * deviation) ** 2 * k * (n - k) / (n * (n - 1))
            eb, _ = radii(n, variance, 2.0, alpha)
            successes += abs(shift) <= eb
        empirical = successes / trials
        lower = empirical - mc_radius
        require(lower >= 1 - alpha, "simulated coverage lower bound")
        simulations.append({
            "seed": 271828, "independent_draws": trials, "blocks_per_draw": n,
            "symmetric_deviation": deviation, "successful_intervals": successes,
            "observed_eb_coverage": empirical, "mc_hoeffding_lower_99_9pct": lower,
        })
    reject(lambda: alpha_budget(0.05, ("0.03", "0.0200000000000000001")), "family alpha")
    reject(lambda: interval([0.0, 1.000001], (-1.0, 1.0), 0.05, 0.0), "support")
    exact_split = alpha_budget("0.05", ("0.02", "0.03"))
    require(all(Q(value) <= Q(cap) for value, cap in zip(exact_split, ("0.02", "0.03"))),
            "budget equality without upward rounding")

    rng = Random(1618)
    state, series = 0.0, []
    for _ in range(80):
        state = 0.96 * state + 0.035 * rng.gauss(0, 1)
        series.append(state / (1 + abs(state)))
    contrasts = [{"id": "correlated", "deltas": series, "range": (-1, 1), "alpha": 0.02}]
    block_ids = [f"block-{i}" for i in range(len(series))]
    reject(lambda: confirmatory_family(contrasts, family_alpha=0.05, epsilon=0,
           block_ids=block_ids, independence_record="fixture"), "serial dependence")
    reject(lambda: confirmatory_family(contrasts, family_alpha=0.05, epsilon=0,
           block_ids=block_ids, independence_record=""), "design provenance")
    contrasts[0]["deltas"] = [rng.uniform(-0.2, 0.2) for _ in series]
    accepted = confirmatory_family(contrasts, family_alpha=0.05, epsilon=0.01,
                                   block_ids=block_ids, independence_record="fixture")
    require(accepted["correlated"][0].instrumental_penalty == 0.02, "instrumental allowance")
    return {"binomial_coverage": coverage, "coverage_simulations": simulations,
            "controls": ["ar1", "missing_design", "alpha", "support"],
            "low_variance_reduction": {"eb_n": n_eb, "hoeffding_n": n_h, "factor": n_h / n_eb}}


def historical_diagnostics(root=ROOT):
    tracked = check_output(["git", "-C", str(root), "ls-tree", "-r", "--name-only", STEP_4A],
                           text=True).splitlines()

    def read(stem):
        match = [path for path in tracked if Path(path).name.startswith(stem)]
        require(len(match) == 1, f"ambiguous archived dataset {stem}")
        raw = check_output(["git", "-C", str(root), "show", f"{STEP_4A}:{match[0]}"])
        return loads(raw, parse_float=Decimal), {"path": match[0], "sha256": sha256(raw).hexdigest()}

    output = []
    for k, expected_n in enumerate((9, 17, 6), 1):
        source, provenance = read(f"INFERENCE_NODE_INPUT_4A_{k}.")
        history, report_provenance = read(f"RESULTADOS_4A_{k}_")
        alphas = alpha_budget(source["alpha_family"], [r["alpha"] for r in source["contrasts"]])
        details = []
        raw_contrasts = history["primary_contrasts_nrmse"]
        for contrast, alpha in zip(source["contrasts"], alphas):
            submitted = list(map(float, contrast["deltas"]))
            archived = raw_contrasts[contrast["id"]]
            values = [float(row["delta_nrmse"]) for row in archived["deltas_by_block"]]
            block_ids = [row["block_id"] for row in archived["deltas_by_block"]]
            require(len(values) == len(set(block_ids)) == len(submitted) == expected_n,
                    "archived block count")
            a, b = map(float, contrast["range"])
            clipped = [min(b, max(a, value)) for value in values]
            require(submitted == values or submitted == clipped,
                    "archived bridge transformed more than clipping")
            original = archived["node_inference"]
            row = {"id": contrast["id"], "n": len(values), "support": [a, b],
                   "block_ids": block_ids,
                   "archive_sign_flip_p": float(contrast["p_value_one_sided"]),
                   "archive_raw_verdict": original["verdict"],
                   "archive_hoeffding_radius": float(original["hoeffding_independent_blocks"]["samplingRadius"])}
            if any(not a <= value <= b for value in values):
                row["interval_status"] = "REJECTED_SUPPORT"
                row["raw_range"] = [min(values), max(values)]
                row["bounded_comparator_clipped_blocks"] = sum(x != y for x, y in zip(values, clipped))
            else:
                metrics = interval(values, (a, b), alpha, float(source["instrument_noise_nrmse"]))
                require(abs(metrics.radius_hoeffding - row["archive_hoeffding_radius"]) < 1e-12,
                        "retrospective radius differs from archived bilateral comparator")
                row.update(asdict(metrics))
                row["interval_status"] = "POST_HOC_DIAGNOSTIC_ONLY"
            details.append(row)
        record = {"campaign": source["campaign_id"], "input": provenance,
                  "report": report_provenance, "contrasts": details}
        if k == 3:
            record["original_port_certificate"] = "UNAVAILABLE_FROZEN_COEFFICIENTS"
            record["original_siso_backbone_diagnostics"] = history["contraction_certificates"][
                "FACTORIZED_SISO_backbones"]
            record["original_siso_variance_ratio"] = history["variance_ratios"][
                "FACTORIZED_INDEPENDENT_SENSORS"]
        output.append(record)
    return {"classification": "POST_HOC_DIAGNOSTIC_ONLY", "commit": STEP_4A, "campaigns": output}


def prospective_curves():
    alpha = 0.05 / 3
    grid = (20, 40, 60, 80, 120, 160, 240, 320, 480, 640, 1000, 1600, 3200, 6400)
    rows = []
    for width in (0.2, 2.0):
        for deviation in (0.005, 0.02):
            for margin in (0.04, 0.08, 0.12):
                n80, n90 = minimum_blocks(width, deviation, margin, alpha, (0.8, 0.9), limit=7000)
                rows.append({
                    "support_width": width, "deviation": deviation, "effective_margin": margin,
                    "n_min_power_80pct": n80, "n_min_power_90pct": n90,
                    "power_by_n": {n: power(n, width, deviation, margin, alpha) for n in grid},
                })
    return {"classification": "PROSPECTIVE_TWO_POINT_SCENARIOS", "method_order": ["EB", "Hoeffding"],
            "alpha": alpha, "rows": rows}
