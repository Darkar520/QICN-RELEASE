"""Synthetic float64 forward checks against rational bilateral port evaluations."""
from fractions import Fraction
import json
from random import Random

import jax.numpy as jnp
import numpy as np

from passive_stop_models import STOP_COUNT, proximal, sort_pairs, transition


def samples():
    # Manufacture b from a known rational solution. This oracle needs no
    # direction choice, sorting network, cumulative sums or branch selection.
    rng = Random(20261213)
    regular = [(0, r, w) for r, w in zip(range(1, 9), range(8), strict=True)]
    ties = [(0, 0, 2), (1, 1, 0), (-1, 1, 3), (1, 2, 4),
            (0, 1, 0), (-1, 2, 1), (0, 1, 2), (0, 1, 5)]
    for bank in (regular, ties, [(0, 0, 0)] * STOP_COUNT):
        for d in (0, 1, -1, 12, -12, Fraction(1, 3), Fraction(-1, 3),
                  Fraction(7, 3), Fraction(-7, 3)):
            for _ in range(8):
                yield Fraction(3), Fraction(d), rng.sample(bank, STOP_COUNT)
    for _ in range(128):
        radii = [rng.randrange(9) for _ in range(STOP_COUNT)]
        bank = [(rng.randint(-r, r), r, Fraction(rng.randrange(17), 8)) for r in radii]
        yield Fraction(rng.randint(8, 32), 4), Fraction(rng.randint(-70, 70), 7), bank


def check():
    rows = []
    for a, d, bank in samples():
        new = [max(-r, min(r, m + d)) for m, r, _ in bank]
        b = a*d + sum(w*y for (_, _, w), y in zip(bank, new, strict=True))
        memory, radii, weights = zip(*bank, strict=True)
        rows.append((a, b, memory, radii, weights, d, new))
    a, b, m, r, w, expected_d, expected_m = [
        jnp.asarray(np.array(column, dtype=np.float64)) for column in zip(*rows, strict=True)
    ]
    d, updated = proximal(a, b, m, r, w)
    if d.dtype != jnp.float64 or updated.dtype != jnp.float64:
        raise AssertionError("float64 required")

    def close(actual, expected):
        np.testing.assert_allclose(actual, expected, atol=1e-12, rtol=1e-12, equal_nan=False)

    close(d, expected_d)
    close(updated, expected_m)
    close(a*d + jnp.sum(w*updated, axis=-1), b)
    # k = 0, D = a - 2, x = 1, v = -1. The transition must use the same b.
    x, v, memory = transition(1., -1., m, b + 2., 0., a - 2., r, w)
    close(x, 1 + expected_d)
    close(v, 2*expected_d + 1)
    close(memory, expected_m)

    keys = r - jnp.where(expected_d < 0, -1., 1.)[:, None]*m
    knots, weights = sort_pairs(keys, w)
    for before, after in zip(np.stack([keys, w], axis=-1),
                             np.stack([knots, weights], axis=-1), strict=True):
        if np.any(np.diff(after[:, 0]) < 0) or sorted(map(tuple, before)) != sorted(map(tuple, after)):
            raise AssertionError("sort_pairs lost a pair or misordered a knot")
    print(json.dumps({
        "verdict": "PROXIMAL_FLOAT64_PASS", "cases": len(rows), "seed": 20261213,
        "max_abs_displacement_error": float(jnp.max(jnp.abs(d - expected_d))),
        "max_abs_memory_error": float(jnp.max(jnp.abs(updated - expected_m))),
        "atol": 1e-12, "rtol": 1e-12, "gradients_checked": False,
        "external_support_certified": False, "external_holdout_used": False,
        "human_review_signed": False,
    }))


if __name__ == "__main__":
    check()
