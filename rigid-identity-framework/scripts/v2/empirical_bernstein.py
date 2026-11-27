"""Fixed-sample inference for independent bounded blocks."""

from dataclasses import dataclass
from decimal import Decimal, InvalidOperation
from fractions import Fraction
from math import fsum, isfinite, log, nextafter, sqrt
from random import Random


@dataclass(frozen=True)
class Interval:
    mean: float
    variance: float
    radius_bernstein: float
    radius_hoeffding: float
    instrumental_penalty: float
    lower_bernstein: float
    upper_bernstein: float | None
    lower_hoeffding: float
    upper_hoeffding: float | None


def alpha_budget(family, allocations):
    """Interpret submitted decimals as exact numbers, including JSON decimals."""
    try:
        cap = Decimal(str(family))
        alphas = [Decimal(str(value)) for value in allocations]
    except InvalidOperation as exc:
        raise ValueError("invalid probability budget") from exc
    if not cap.is_finite() or not 0 < cap < 1 or not alphas:
        raise ValueError("invalid probability budget")
    if any(not alpha.is_finite() or not 0 < alpha < 1 for alpha in alphas):
        raise ValueError("invalid individual allocation")
    # Fraction conversion prevents Decimal-context rounding of many allocations.
    if sum(map(Fraction, alphas)) > Fraction(cap):
        raise ValueError("family alpha exceeded")
    # Conversion must never increase an allocation after the exact sum check.
    rounded = [float(alpha) for alpha in alphas]
    return tuple(nextafter(value, 0.0) if Fraction(value) > Fraction(alpha) else value
                 for value, alpha in zip(rounded, alphas))


def radii(n, variance, width, alpha, *, two_sided=True):
    if n < 2 or not all(isfinite(x) for x in (variance, width, alpha)):
        raise ValueError("invalid radius parameters")
    if not 0 < alpha < 1 or width <= 0 or variance < 0:
        raise ValueError("invalid radius parameters")
    per_tail = alpha / (2 if two_sided else 1)
    if not per_tail:
        raise ValueError("unrepresentable tail probability")
    log_bernstein = log(2) - log(per_tail)
    log_hoeffding = -log(per_tail)
    bernstein = sqrt(2 * (variance / n) * log_bernstein) + (
        7 * width / 3 * log_bernstein / (n - 1)
    )
    return bernstein, width * sqrt(log_hoeffding / (2 * n))


def interval(blocks, support, alpha, epsilon, *, two_sided=True):
    """Arithmetic only. For confirmed inference use confirmatory_family."""
    a, b = support
    if (
        not all(isfinite(x) for x in (a, b, b - a, epsilon))
        or not a < b
        or epsilon < 0
        or len(blocks) < 2
        or any(not isfinite(x) or not a <= x <= b for x in blocks)
    ):
        raise ValueError("invalid instrumental bound, support or block value")
    n = len(blocks)
    center = fsum(value / n for value in blocks)
    variance = fsum((value - center) ** 2 / (n - 1) for value in blocks)
    eb, h = radii(n, variance, b - a, alpha, two_sided=two_sided)
    penalty = 2 * epsilon
    if not all(isfinite(x) for x in (eb, h, penalty)):
        raise ValueError("unrepresentable interval")
    return Interval(
        center, variance, eb, h, penalty,
        center - eb - penalty, center + eb + penalty if two_sided else None,
        center - h - penalty, center + h + penalty if two_sided else None,
    )


def dependence_p_value(blocks, *, permutations=999, seed=0):
    """Permutation alarm for lag-one serial dependence on exchangeable blocks."""
    if len(blocks) < 4 or permutations < 1 or any(not isfinite(x) for x in blocks):
        raise ValueError("insufficient or invalid ordered blocks")
    center = fsum(x / len(blocks) for x in blocks)
    centered = [x - center for x in blocks]
    scale = max(map(abs, centered))
    if not scale:
        return 1.0
    centered = [x / scale for x in centered]

    def statistic(seq):
        return abs(fsum(left * right for left, right in zip(seq, seq[1:])))

    observed = statistic(centered)
    if observed == 0:
        return 1.0
    rng = Random(seed)
    hits = 1
    for _ in range(permutations):
        rng.shuffle(centered)
        hits += statistic(centered) >= observed
    return hits / (permutations + 1)


def confirmatory_family(contrasts, *, family_alpha, epsilon, block_ids,
                        independence_record, dependence_alpha=0.01):
    """Consume a predeclared block design record and enforce negative controls.

    This check expects separate, authenticated experimental custody. Neither
    a nonempty record nor a quiet permutation alarm proves independence.
    """
    if not isinstance(independence_record, str) or not independence_record.strip():
        raise ValueError("independent-block design provenance required")
    if len(block_ids) < 4 or len(block_ids) != len(set(block_ids)):
        raise ValueError("invalid ordered independent block identifiers")
    if not 0 < dependence_alpha < 1:
        raise ValueError("invalid dependence alarm")
    ids = [row["id"] for row in contrasts]
    if len(set(ids)) != len(ids):
        raise ValueError("duplicate contrast identifier")
    alphas = alpha_budget(family_alpha, [row["alpha"] for row in contrasts])
    results = {}
    for row, alpha in zip(contrasts, alphas):
        blocks = row["deltas"]
        if len(blocks) != len(block_ids):
            raise ValueError("contrast does not cover the declared ordered blocks")
        result = interval(blocks, row["range"], alpha, epsilon)
        dependence = dependence_p_value(blocks)
        if dependence <= dependence_alpha:
            raise ValueError(f"serial dependence alarm: {row['id']}")
        results[row["id"]] = (result, dependence)
    return results


def symmetric_two_point(n, deviation):
    """Enumerate binomial (n, 1/2) outcomes as (mean shift, V_n, mass)."""
    mid = n // 2
    masses = [0.0] * (n + 1)
    masses[mid] = 1.0
    for k in range(mid, 0, -1):
        masses[k - 1] = masses[k] * k / (n - k + 1)
    for k in range(mid, n):
        masses[k + 1] = masses[k] * (n - k) / (k + 1)
    total = fsum(masses)
    for k, mass in enumerate(masses):
        if mass:
            yield (
                deviation * (2 * k / n - 1),
                (2 * deviation) ** 2 * k * (n - k) / (n * (n - 1)),
                mass / total,
            )


def power(n, width, deviation, effective_margin, alpha):
    """Exact binomial power up to floating-point evaluation of the sum.

    The symmetric two-point planning law is a prospective scenario. The
    effective margin is the expected mean less threshold and noise penalty.
    """
    constant, h = radii(n, 0.0, width, alpha)
    coefficient = 2 * (log(4) - log(alpha)) / n
    smallest = effective_margin - deviation
    largest = effective_margin + deviation
    max_eb = constant + sqrt(coefficient * deviation ** 2 * n / (n - 1))
    eb_limit = 1.0 if smallest > max_eb else 0.0 if largest <= constant else None
    h_limit = 1.0 if smallest > h else 0.0 if largest <= h else None
    if eb_limit is not None and h_limit is not None:
        return eb_limit, h_limit
    eb_mass, h_mass = [], []
    for shift, variance, mass in symmetric_two_point(n, deviation):
        if eb_limit is None and effective_margin + shift > sqrt(coefficient * variance) + constant:
            eb_mass.append(mass)
        if h_limit is None and effective_margin + shift > h:
            h_mass.append(mass)
    return (
        fsum(eb_mass) if eb_limit is None else eb_limit,
        fsum(h_mass) if h_limit is None else h_limit,
    )


def minimum_blocks(width, deviation, margin, alpha, targets, *, limit=5000):
    if not 2 * deviation <= width or not all(0 < t < 1 for t in targets):
        raise ValueError("invalid planning scenario")
    first = [[None, None] for _ in targets]
    for n in range(2, limit + 1):
        values = power(n, width, deviation, margin, alpha)
        for row, threshold in zip(first, targets):
            for method, probability in enumerate(values):
                if row[method] is None and probability >= threshold:
                    row[method] = n
        if all(all(row) for row in first):
            break
    return first


if __name__ == "__main__":
    from argparse import ArgumentParser
    from dataclasses import asdict
    from json import dumps, load
    from pathlib import Path
    from re import fullmatch

    parser = ArgumentParser(description=__doc__)
    parser.add_argument("blocks", type=Path)
    args = parser.parse_args()
    try:
        with args.blocks.open(encoding="utf-8") as file:
            inputs = load(file, parse_float=Decimal)
        n = inputs["planned_blocks"]
        if type(n) is not int or n != len(inputs["block_ids"]):
            raise ValueError("observed block count differs from fixed design")
        record = inputs["independence_record_sha256"]
        if not isinstance(record, str) or fullmatch(r"[0-9a-f]{64}", record) is None:
            raise ValueError("independence record requires a SHA-256 digest")
        for contrast in inputs["contrasts"]:
            a, b = contrast["range"]
            if any(not a <= sample <= b for sample in contrast["deltas"]):
                raise ValueError("raw contrast outside declared support")
            contrast["deltas"] = list(map(float, contrast["deltas"]))
            contrast["range"] = list(map(float, contrast["range"]))
        checked = confirmatory_family(
            inputs["contrasts"], family_alpha=inputs["family_alpha"],
            epsilon=float(inputs["instrumental_epsilon"]), block_ids=inputs["block_ids"],
            independence_record=record,
        )
        receipt = {
            "status": "FIXED_DESIGN_INTERVALS_COMPUTED",
            "results": {name: {**asdict(result), "dependence_p": alarm}
                        for name, (result, alarm) in checked.items()},
        }
    except (KeyError, OSError, TypeError, ValueError) as error:
        receipt = {"status": "FIXED_DESIGN_REJECTED", "detail": str(error)}
    receipt["external_support_certified"] = False
    print(dumps(receipt, indent=2, allow_nan=False))
    raise SystemExit(0 if "results" in receipt else 2)
