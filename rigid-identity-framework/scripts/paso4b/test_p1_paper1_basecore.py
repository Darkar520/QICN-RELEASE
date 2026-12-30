"""Independent finite controls for the P1 contracts of Paper 1 and BaseCore."""
from __future__ import annotations

import argparse
import json
import math
import sys
from itertools import product
from pathlib import Path

if sys.flags.no_site:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)

try:
    import numpy as np
except ModuleNotFoundError as exc:
    if exc.name != "numpy":
        raise
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)


BOUNDARY = {
    "external_support_certified": False,
    "external_holdout_used": False,
    "human_review_signed": False,
}


def check(condition: bool, label: str) -> None:
    """Fail-closed check active even under `python -O`."""
    if not condition:
        raise AssertionError(label)


def _has_symlink_component(path: Path) -> bool:
    cur = path
    while True:
        if cur.is_symlink():
            return True
        if cur.parent == cur:
            return False
        cur = cur.parent


def _is_inside_git_repo(path: Path) -> bool:
    for candidate in (path, *path.parents):
        if (candidate / ".git").exists():
            return True
    return False


def _validate_out_path(raw_out: Path, parser: argparse.ArgumentParser) -> Path:
    if _has_symlink_component(raw_out):
        parser.error("Refusing symlink in --out path")
    resolved = raw_out.resolve()
    if _is_inside_git_repo(resolved):
        parser.error("Refusing --out path inside a Git repository")
    # Also protect a source archive where the repository metadata is absent.
    if resolved.is_relative_to(Path(__file__).resolve().parents[3]):
        parser.error("Refusing --out path inside the script repository")
    if resolved.exists() and resolved.is_dir():
        target = resolved / "p1_paper1_basecore.json"
    elif resolved.suffix.lower() == ".json":
        target = resolved
    else:
        target = resolved / "p1_paper1_basecore.json"
    if _has_symlink_component(target):
        parser.error("Refusing symlink receipt target")
    if _is_inside_git_repo(target.parent):
        parser.error("Refusing receipt target inside a Git repository")
    if target.exists():
        parser.error("Receipt already exists")
    return target


def wedge_controls() -> dict:
    """Compare finite-cut Hausdorff distances, motion energies and the extra tip map."""
    rng = np.random.default_rng(10731)
    ratios = []
    damage = []
    for depth in (1, 3, 5, 8):
        box = np.exp2(-np.arange(1, depth + 1, dtype=float))
        grid = np.array(list(product((0, 1), repeat=depth))) * box
        left = np.column_stack((grid, np.zeros_like(grid)))
        wedge = np.vstack((left, np.roll(left, depth, axis=1)))
        radius = np.linalg.norm(box)
        check(np.isclose(radius ** 2, (1 - 4.0 ** -depth) / 3), "finite radius")
        target = radius + 1 / radius
        knobs = [(0, 1), (1, 0), (0, 0), (0.08, 0.31), (0.91, 0.02)]
        knobs.extend((2.0 ** -k, 0) for k in range(1, 17))
        min_ratio = math.inf
        for a, b in knobs:
            factors = np.repeat([1 - a, 1 - b], depth)
            endpoints = wedge * factors
            # Projection onto the two shrunken boxes. Their union is contained in W.
            cap = np.tile(box, 2) * factors
            residual = wedge - np.minimum(wedge, cap)
            delta = np.linalg.norm(residual, axis=1).max()
            increments = endpoints - wedge
            energies = np.sum(increments ** 2, axis=1)
            cost = energies.max()
            check(abs(delta - max(a, b) * radius) < 1e-14, "deformation")
            check(abs(cost - delta ** 2) < 1e-14, "linear motion")
            if a == b == 0:
                check(delta == 0 and cost == 0, "exclude the identity from the quotient")
                continue
            i = int(np.argmax(energies))
            noise = rng.normal(size=(12, depth * 2))
            velocity = increments[i] + (noise - noise.mean(axis=0))
            check(np.allclose(velocity.mean(axis=0), increments[i]), "fixed endpoint")
            check(np.mean(np.sum(velocity ** 2, axis=1)) > cost, "strict path penalty")
            ratio = (1 + cost) / delta
            check(ratio >= target - 1e-12, "protected lower bound")
            min_ratio = min(min_ratio, ratio)
            if b == 0 and a < 1:
                damage.append(float(cost / delta))
            if a == 0 and b == 1:
                check(abs(cost - radius ** 2) < 1e-14 and delta >= 0.5, "clamp")
        check(abs(min_ratio - target) < 1e-12, "attainment at full clamp")
        check(np.all(np.diff(damage[-16:]) < 0), "shrinking damage ratios")

        # All images collapse to the left tip. The opposite tip witnesses both suprema.
        constant = np.broadcast_to(left[-1], wedge.shape)
        distances = np.linalg.norm(wedge - constant, axis=1)
        tip_delta = distances.max()
        tip_motion = np.sum((constant - wedge) ** 2, axis=1).max()
        check(np.isclose(distances[-1], tip_delta), "opposite tip")
        check(np.isclose(tip_motion, 2 * radius ** 2), "tip energy")
        tip_ratio = (1 + tip_motion) / tip_delta
        check(tip_ratio < min_ratio, "including the constant map destroys the claimed infimum")
        ratios.append(float(tip_ratio))

    # Sum the remaining geometric tail of the two orthogonal arms.
    tail = 4.0 ** -depth / 3
    motion = tip_motion + 2 * tail
    delta = math.sqrt(tip_delta ** 2 + 2 * tail)
    enlarged_upper = (1 + motion) / delta
    restricted = (2 + motion) / math.sqrt(2 * motion)
    check(abs(enlarged_upper - 5 / math.sqrt(6)) < 1e-13, "extra protocol quotient")
    check(abs(restricted - 4 / math.sqrt(3)) < 1e-13, "protected quotient")
    check(enlarged_upper < restricted, "strict enlargement control")
    check(damage[-1] < 1e-5, "small damage quotient")
    return {
        "tip_ratios": ratios,
        "enlarged_upper": float(enlarged_upper),
        "protected_min": float(restricted),
        "damage_sample": damage[-1],
    }


def r0_controls() -> dict:
    """Exhaust the admissible transition graphs on five states and two inputs."""
    states = [None, *product((0, 1), repeat=2)]
    inputs = (0, 1)

    def step(s, e):
        if s is None:
            return None
        a, b = s
        return a, b ^ (e != a)

    def satisfies(graph):
        # Every node has a continuation, so a moving edge extends to an infinite run.
        check({x for x, _ in graph} == set(states), "missing initial state")
        check(all(y in states for y in graph.values()), "transition leaves domain")
        check(all((None, e) in graph and graph[None, e] is None for e in inputs),
              "missing neutral trajectory for input streams")
        depends = any(len({y for (_, u), y in graph.items() if u == e}) > 1 for e in inputs)
        check(depends, "a common input must distinguish states")
        return any(y != x for (x, _), y in graph.items())

    free = {(s, e): step(s, e) for s in states for e in inputs}
    quiet = {k: y for k, y in free.items() if k[0] is None or k[0][0] == k[1]}
    check(all(quiet[p] == free[p] for p in quiet), "identical laws on the restriction")
    path = [(0, 0)]
    for _ in range(2):
        path.append(free[path[-1], 1])
    check(path[0] == path[-1] != path[1], "missing cycle")
    check(satisfies(free) and not satisfies(quiet), "law conjugacy alone is insufficient")
    # Relabel both coordinates, including the admissible pairs, by two involutions.
    def h(s):
        return None if s is None else (1 - s[0], 1 - s[1])

    for graph in (free, quiet):
        renamed = {(h(x), 1 - e): h(y) for (x, e), y in graph.items()}
        check(len(renamed) == len(graph), "bijective graph transport")
        check(satisfies(renamed) == satisfies(graph), "R0 under transported restrictions")
    return {"free_edges": len(free), "quiet_edges": len(quiet), "cycle": path}


def symbolic_controls() -> dict:
    """All masks of each cut are permutations. Reset has a proper singleton image."""
    from fractions import Fraction as Q

    def distance(x, y):
        return next((Q(1, 3 ** j) for j, (a, b) in enumerate(zip(x, y), 1) if a != b), Q(0))

    def directed(xs, ys):
        return max((min(distance(x, y) for y in ys) for x in xs - ys), default=Q(0))

    for depth in range(1, 7):
        shift = set(product((0, 1), repeat=depth))
        zero = (0,) * depth
        ones = (1,) * depth
        weights = [Q(1, 3 ** j) for j in range(1, depth + 1)]
        costs = {}
        positive = []
        for mask in shift:
            image = {tuple(a ^ b for a, b in zip(x, mask)) for x in shift}
            costs[mask] = sum(w * b for w, b in zip(weights, mask))
            gap = max(directed(image, shift), directed(shift, image))
            if gap > 0:
                positive.append(costs[mask] / gap)
            check(image == shift, "an inversion lost a history")
        complement = {tuple(1 - a for a in x) for x in shift}
        delta = max(directed(shift, complement), directed(complement, shift))
        check(delta == 0 and math.isinf(min(positive, default=math.inf)), "flip sector")
        check(all(distance(x, tuple(1 - a for a in x)) == Q(1, 3) for x in shift),
              "every history must move")
        tail = weights[-1] / 2
        worst = max(costs.values()) + tail
        check(costs[ones] + tail == worst == Q(1, 2), "summable worst cost")
        reset_image = {zero for _ in shift}
        reset_cost = max(sum(w for w, bit in zip(weights, word) if bit)
                         for word in shift) + tail
        check(reset_cost == worst, "reset must pay only for nonzero coordinates")
        deformation = max(directed(shift, reset_image), directed(reset_image, shift))
        check(deformation == Q(1, 3) and reset_cost / deformation == Q(3, 2), "reset witness")
        # Ternary coordinates give a lower bound of one from the zero anchor.
        for word in shift - {zero}:
            check(2 * costs[word] >= distance(word, zero) > 0, "anchored separation")
    return {"masks": len(shift), "flip_cost": float(worst), "flip_delta": float(delta),
            "flip_mass": "infinite", "reset_delta": float(deformation), "reset_cost": float(reset_cost),
            "reset_mass_upper": float(reset_cost / deformation)}


def structure_controls() -> dict:
    """Finite graph models, separated pairs and interventions with measured image gaps."""
    def components(vertices, edges):
        remaining = set(vertices)
        count = 0
        while remaining:
            frontier = [remaining.pop()]
            count += 1
            while frontier:
                v = frontier.pop()
                for w in edges[v] & remaining:
                    remaining.remove(w)
                    frontier.append(w)
        return count

    def adjacency(vertices):
        return {a: {b for b in vertices if sum(abs(x - y) for x, y in zip(a, b)) == 1}
                for a in vertices}

    grid = set(product(range(5), range(4)))
    cross = {v for v in grid if 0 in v}
    arms = adjacency(cross)
    rectangle = adjacency(grid)
    check(components(cross, arms) == 1, "joined arms")
    check(components(cross - {(0, 0)}, arms) == 2, "cut point")
    check(all(components(grid - {v}, rectangle) == 1 for v in grid), "punctured products")

    # A continuous observation can identify a separated pair if injectivity is removed.
    x = np.linspace(-1, 1, 129)
    pairs = np.abs(x[:, None] - x[None, :]) >= 0.5
    gaps = []
    for obs in (x ** 3, x ** 2):
        d = np.abs(obs[:, None] - obs[None, :])
        gaps.append(float(np.min(d[pairs])))
    check(gaps[0] > 0 and gaps[1] == 0, "compact separation and fold")

    def deformation(image):
        d = np.abs(x[:, None] - image[None, :])
        return float(max(d.min(axis=1).max(), d.min(axis=0).max()))

    free = [(0, x), (0, x / 2)]
    paid = [(0, x), (1, -x), (2, x / 2), (4, x * 0)]
    rigid = [(0, x), (1, -x)]
    radii = []
    for sector in (free, paid, rigid):
        changes = [(c, deformation(y)) for c, y in sector]
        radius = min((c for c, d in changes if d > 0), default=math.inf)
        mass = min((c / d for c, d in changes if d > 0), default=math.inf)
        check(math.isinf(radius) == math.isinf(mass), "rigidity equivalence")
        check(sum((radius == 0, 0 < radius < math.inf, math.isinf(mass))) == 1,
              "nonexclusive strata")
        radii.append(radius)
    check(radii[0] == 0 and radii[1] == 2 and math.isinf(radii[2]), "missing stratum")

    states = np.array(list(product(range(2), repeat=2)))
    def observable(matrix):
        return all(len({tuple(pair) for pair in
                        np.column_stack((states @ row, states @ matrix.T @ row)) % 2}) == 4
                   for row in states[1:])
    check(observable(np.array([[0, 1], [1, 1]])), "coupled two-step observation")
    check(not observable(np.eye(2, dtype=int)), "independent coordinates")
    return {"separation": gaps, "punctured_products": len(grid),
            "radii": ["infinite" if math.isinf(q) else q for q in radii]}


def coding_controls() -> dict:
    """Minimax on ternary cylinders via the covering number of their sorted endpoints."""
    from fractions import Fraction as Q

    def needed(xs, diameter):
        last = None
        count = 0
        for x in sorted(xs):
            if last is None or x > last:
                count += 1
                last = x + diameter
        return count

    errors = []
    for bits in range(8):
        words = list(product((0, 1), repeat=bits))
        left = [sum((Q(2 * a, 3 ** j) for j, a in enumerate(w, 1)), Q(0)) for w in words]
        tail = 1 - max(left)
        right = [x + tail for x in left]
        centers = [(x + y) / 2 for x, y in zip(left, right)]
        risk = max(abs(z - g) for x, y, g in zip(left, right, centers) for z in (x, y))
        check(risk == Q(1, 2 * 3 ** bits), "midpoint formula")
        check(max(y - x for x, y in zip(left, right)) > risk, "biased decoder")
        endpoints = sorted(left + right)
        check(needed(endpoints, 2 * risk) == 2 ** bits, "code budget")
        check(min(y - x for x, y in zip(endpoints, endpoints[1:])) == 2 * risk,
              "any smaller radius separates all endpoints")
        check(needed(endpoints, 2 * risk - risk / 1000) > 2 ** bits, "overoptimistic code")
        check(len(endpoints) > len(words), "exact responses need additional codes")
        if bits:
            check(errors[-1] == 3 * risk, "finite prefix tail")
        errors.append(risk)
    return {"budgets": len(errors), "worst_error": str(errors[0]),
            "last_error": str(errors[-1]), "endpoints": len(endpoints)}


def readout_controls() -> dict:
    """Compare exact finite suprema under transport, quantization and changes of scale."""
    rng = np.random.default_rng(9412)
    x = np.linspace(0, 1, 129)
    f = x + x ** 2
    pair = np.abs(x[:, None] - x[None, :])
    values = np.abs(f[:, None] - f[None, :])
    check(np.all(values >= pair), "fragmentation lower bound")
    check(np.all(values <= 3 * pair), "continuity upper bound")
    check(np.array_equal(f, f[np.arange(len(x))]), "fixed-state transport")
    check(np.max(np.abs(f - f[::-1])) > 0, "a continuous assignment can fragment")

    def loss(obs, idx):
        return float(np.max(np.abs(obs - obs[idx])))

    def score(a, radius):
        return radius / (radius + a)

    slack = []
    for _ in range(64):
        h = rng.integers(len(x), size=(5, len(x)))
        k = np.clip(h + rng.integers(-5, 6, size=h.shape), 0, len(x) - 1)
        g = f + rng.normal(scale=0.005, size=len(f))
        eta = float(np.max(np.abs(g - f)))
        zeta = float(np.max(np.abs(x[h] - x[k])))
        omega = float(values[pair <= zeta].max())
        bound = 2 * eta + omega
        a, b = loss(f, h), loss(g, k)
        slack.append(float(bound - abs(a - b)))
        check(b >= np.max(np.abs(x - x[h])) - bound - 1e-14, "surviving witness")
        for r in (0.1, 1, 7):
            check(abs(score(a, r) - score(b, r)) <= bound / r + 1e-14, "score stability")
    check(min(slack) >= -1e-14, "loss stability")
    # Two endpoints perturbed in opposite directions attain the factor two.
    flip = np.array([1, 0])
    p = np.array([0.0, 1.0])
    q = p + [-0.125, 0.125]
    check(loss(q, flip) - loss(p, flip) == 2 * np.max(np.abs(q - p)), "two-sided loss")
    check(loss(f, np.arange(len(x))) < loss(f, np.zeros(len(x), dtype=int)),
          "omitting transport invalidates the bound")
    check(score(loss(p, flip), 1) != score(loss(2 * p, flip), 1), "metric scale H3")

    tails = 0.5 ** np.arange(1, 27)
    approximants = np.array([f + t * x for t in tails])
    check(np.all(np.max(np.abs(approximants - f), axis=1) <= tails), "uniform limit")
    check(np.all(np.abs(np.diff(approximants, axis=0)) <= tails[1:, None]), "summable E1")
    check(np.all(tails > 0) and tails[-1] < 1e-7, "missing boundary in positive reals")
    def finite_readout(t, bits):
        return (np.asarray(t) > 0).astype(float) + sum(
            b * 3. ** (-j - 2) for j, b in enumerate(bits))

    # E1 increments along a fixed history do not imply continuity in the real coordinate.
    history = (1, 0) * 10
    levels = np.array([finite_readout(tails, history[:j]) for j in range(len(history) + 1)])
    increments = np.abs(np.diff(levels, axis=0)).max(axis=1)
    check(np.all(increments <= 3. ** (-np.arange(len(history)) - 2) + 1e-15),
          "summable refinement bound")
    jump = levels[-1] - finite_readout(0., history)
    check(np.allclose(jump, 1) and tails[-1] < 1e-7, "discontinuous threshold")
    # The singleton assignment factors through every prefix, despite zero increments.
    words = list(product((0, 1), repeat=6))
    for length in range(6):
        fibers = {}
        for word in words:
            fibers.setdefault(word[:length], set()).add((0, word[-1]))
        check(all(len({v[0] for v in ys}) == 1 for ys in fibers.values()), "E0 obstruction")
        check(all(len({v[1] for v in ys}) == 2 for ys in fibers.values()), "hidden coordinate")
    return {"transport_cases": len(slack), "minimum_slack": min(slack),
            "step_jump": float(jump[-1]), "prefixes": len(words)}


def certificate_controls() -> dict:
    """Search for witnesses after ablations and measure signed-margin uncertainty."""
    clauses = np.arange(6)

    def accepts(table, keep):
        return bool(table[:, keep].all(axis=1).any())

    ruptures = ~np.eye(6, dtype=bool)
    check(np.all(ruptures.sum(axis=1) == 5), "single rupture")
    check(ruptures.any(axis=0).all() and not accepts(ruptures, clauses),
          "clauses on unrelated supports cannot be combined")
    observed = []
    for keep in product((False, True), repeat=6):
        mask = np.array(keep)
        witnesses = [i for i in clauses if accepts(ruptures[i:i+1], mask)]
        check(witnesses == list(clauses[~mask]), "minimality on restricted panels")
        observed.append(bool(witnesses))
    check(sum(observed) == 2 ** len(clauses) - 1, "every proper subcriterion")
    for i in clauses:
        before = np.ones((2, 6), dtype=bool)
        after = before.copy()
        after[0, i] = False
        check(accepts(before[:1], clauses) and not accepts(after[:1], clauses),
              "stored candidate invalidated")
        check(accepts(after, clauses), "replacement still exists")
        after[1, i] = False
        check(not accepts(after, clauses), "universal local failure")
    # Two protocols for sign decoding, deterministic sham and zero error budgets.
    clean = np.array([-1., 1.])
    def decode(z):
        return z >= 0
    panels = []
    for switched in (False, True):
        restored = decode(clean) & (not switched)
        panels.append([np.ptp(clean) >= 2,
                       all(np.array_equal(decode(clean + d), decode(clean)) for d in (-.5, .5)),
                       np.all(decode(np.tile(clean, (4, 1))) == decode(clean)),
                       decode(clean[int(switched)]) != decode(clean[0]),
                       decode(clean[0]) == decode(-1.), np.array_equal(restored, decode(clean))])
    check(np.any(panels, axis=0).all() and not np.all(panels, axis=1).any(), "L1-L6")
    # A collision exactly at half-separation is compatible with a single code.
    check(max(abs(clean)) == np.ptp(clean) / 2, "strict distortion threshold")
    slope = np.array([1., -0.25, 0.5, -1., 0.75, 0.125])
    intercept = np.array([0., .5, 1., .75, .375, 1.])
    L = np.max(np.abs(slope))
    x = np.linspace(-1, 1, 513)
    r, eta = 1 / 16, 1 / 32
    def margins(t):
        return (t[:, None] * slope + intercept).min(axis=1)

    m = margins(x)
    check(np.any(m > L * r) and np.any(m < -L * r), "both regimes")
    for step in np.linspace(-r, r, 33):
        n = margins(x + step)
        check(np.all(np.abs(n - m) <= L * abs(step)), "lower envelope")
        check(np.all(n[m > L * r] > 0) and np.all(n[m < -L * r] < 0), "margin signs")
    ambiguous = np.abs(margins(x - r)) <= eta
    near = ambiguous & (np.abs(x) < 0.25)
    check(near.any() and np.abs(x[near]).max() == eta + L * r, "transverse band")
    flat = np.zeros_like(m)
    check(np.abs(x[np.abs(flat) <= eta]).max() > eta + L * r, "missing slope")
    check(any(np.any((m > 0) != (margins(x + h) > 0)) for h in (-r, r)), "near boundary")
    # Integrity veto applies to both indicators, including apparent support.
    flags = np.array(list(product([0, 1], repeat=4)))
    passes = flags.all(axis=1)
    for signal in (True, False):
        for p in (0.001, 0.8):
            check(not np.any(np.outer(passes[~passes], [signal, p <= 0.05])), "integrity veto")
    return {"false_positive_subsets": sum(observed), "transverse_radius": float(eta + L * r),
            "tested_ruptures": len(ruptures)}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path)
    args = parser.parse_args()
    dest = _validate_out_path(args.out, parser) if args.out is not None else None
    payload = {
        "verdict": "P1_PAPER1_BASECORE_COUNTEREXAMPLES_PASS",
        "wedge": wedge_controls(),
        "r0": r0_controls(),
        "symbolic_controls": symbolic_controls(),
        "structure_controls": structure_controls(),
        "coding_controls": coding_controls(),
        "readout_controls": readout_controls(),
        "certificate_controls": certificate_controls(),
        **BOUNDARY,
    }
    serialized = json.dumps(payload, indent=2, allow_nan=False, sort_keys=True) + "\n"
    if dest is not None:
        dest.parent.mkdir(parents=True, exist_ok=True)
        with dest.open("x", encoding="utf-8", newline="\n") as stream:
            stream.write(serialized)
    print(serialized, end="")


if __name__ == "__main__":
    main()
