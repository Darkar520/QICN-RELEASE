"""Exact paired shift inversion and bounded diagnostic intervals for 4A."""

import math
from dataclasses import asdict
from fractions import Fraction


def exact_shift_interval(values, alpha):
    """Invert the paired absolute-mean sign-flip test under shift symmetry.

    For a proper subset with mean a and complement mean b, its permutation
    is at least as extreme as the observed contrast precisely on [a,b].
    Every such interval contains the observed mean, so inversion is connected.
    """
    n = len(values)
    if not 2 <= n <= 18:
        raise ValueError("exact paired inversion requires 2 to 18 independent blocks")
    ratios = [Fraction(str(value)) for value in values]
    common = math.lcm(*(value.denominator for value in ratios))
    units = [int(value * common) for value in ratios]
    count = 1 << n
    full = sum(units)
    sums = [0] * count
    starts, ends = [], []
    positive = negative = absolute = 0
    for mask in range(count):
        if mask:
            bit = mask & -mask
            sums[mask] = sums[mask ^ bit] + units[bit.bit_length() - 1]
        subset = sums[mask]
        statistic = full - 2 * subset
        positive += statistic >= full
        negative += statistic <= full
        absolute += abs(statistic) >= abs(full)
        k = mask.bit_count()
        if 0 < k < n:
            x, y = Fraction(subset, k), Fraction(full - subset, n - k)
            starts.append(min(x, y))
            ends.append(max(x, y))
    threshold = (alpha * count).__floor__() + 1 - 2
    if threshold <= 0:
        bounds = [None, None]
    else:
        lo = sorted(starts)[threshold - 1]
        hi = sorted(ends, reverse=True)[threshold - 1]
        bounds = [float(lo / common), float(hi / common)]
    return {"bounds": bounds, "permutations": count, "p_greater": positive / count,
            "p_less": negative / count, "p_bilateral": absolute / count,
            "domain": "paired finite-sample shift symmetry"}


def contrast_statistics(values, alpha, epsilon, interval):
    exact = exact_shift_interval(values, alpha)
    eligible = all(-1 <= x <= 1 for x in values)
    empirical = asdict(interval(values, (-1.0, 1.0), float(alpha), epsilon)) if eligible else None
    return {
        "deltas": values, "mean": math.fsum(values) / len(values),
        "sign_flip": exact,
        "eb_post_hoc": empirical,
        "eb_status": "DIAGNOSTIC_POST_HOC" if eligible else "BLOCKED_OUT_OF_FROZEN_SUPPORT",
        "eb_support": [-1.0, 1.0],
    }
