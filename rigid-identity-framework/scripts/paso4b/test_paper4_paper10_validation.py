"""Synthetic internal controls for Papers IV and X. Run with python3 -B."""
import json
import subprocess
import sys
from pathlib import Path
from fractions import Fraction as F
from itertools import combinations, product
from math import comb, exp, log, nextafter, prod, sqrt

if sys.flags.no_site:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)
try:
    import numpy as np
except ModuleNotFoundError as exc:
    if exc.name != "numpy":
        raise
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2) from None

HALF, GAMMA, ALPHA = F(1, 2), F(3, 4), F(1, 20)


def mass(n, k, p):
    return comb(n, k) * p**k * (1 - p)**(n - k)


def tail(n, k, p=HALF):
    return sum(mass(n, j, p) for j in range(k, n + 1))


def test_protocol():
    # Same manifest, six injected defects followed by the clean replay.
    def specific(results):
        return results[-1] and not any(results[:-1])

    assert specific([False] * 6 + [True])
    assert all(not specific([v] * 7) for v in (True, False))
    for admissible, significant, advantage in product((0, 1), repeat=3):
        support = admissible * significant
        upgrade = support * advantage
        if not admissible:
            assert not support
        if not advantage:
            assert not upgrade
        if significant and not admissible:
            assert significant > support
        if support and not advantage:
            assert support > upgrade
    # Quarantine excludes the seed mismatch without returning literal rejection.
    verdicts = ["reject", "quarantine"] + ["reject"] * 4 + ["accept"]
    assert specific([v == "accept" for v in verdicts])
    assert not all(v == "reject" for v in verdicts[:-1])
    # Opaque mock digest fixture only. Equality of fields is not byte identity.
    records = [(b"A", "same"), (b"B", "same")]
    assert records[0][1] == records[1][1] and records[0][0] != records[1][0]
    # Same recorded law but a dependent seed changes the decision law.
    pairs = list(product((0, 1), repeat=2))
    assert sum(x == z for x, z in pairs) == 2
    dependent = [(x, x) for x, _ in pairs]
    assert sum(x == z for x, z in dependent) == 4
    assert sum(x for x, _ in dependent) == sum(x for x, _ in pairs)


def test_campaign():
    size, power, relaxed = tail(20, 15), tail(20, 15, F(4, 5)), tail(20, 14)
    assert size == F(5425, 262144) < ALPHA < relaxed
    assert power > F(4, 5)
    dependent = [(bit,) * 20 for bit in (0, 1)]
    assert F(sum(sum(row) >= 15 for row in dependent), 2) == HALF > size
    assert F(4, 5) * F(1, 4) - F(1, 5) == 0  # mean null, yet 4/5 positive
    labels = list(product((0, 1), repeat=5))
    blind = F(sum(all(row) for row in labels), len(labels))
    hidden = dict(enumerate(labels))
    copied = F(sum(hidden[i] == row for i, row in enumerate(labels)), len(labels))
    repeated = F(sum(4 * sum(row) >= 10 for row in product((0, 1), repeat=3)), 8)
    selected = F(sum(all(x) or all(y) for x, y in product(labels, repeat=2)), 1024)
    assert blind == F(1, 32) and copied == 1
    assert repeated == F(1, 8) > ALPHA > tail(12, 10) == F(79, 4096)
    assert min(tail(3, j) for j in range(4)) > ALPHA
    assert selected == F(63, 1024) > ALPHA > blind
    for p, k in product((F(0), blind, HALF, F(1)), range(9)):
        union = 1 - (1-p)**k
        assert union <= k*p
        if k >= 2 and 0 < p < 1:
            assert union > p
    # Heterogeneous independent scores, contrasted with a shared sign.
    radius = sqrt(2 * log(1 / ALPHA) / 10)
    ps = [F(1, 4), F(3, 4)] * 5
    rejection = sum(prod(p if b else 1-p for p, b in zip(ps, bits))
                    for bits in product((0, 1), repeat=10)
                    if sum(bits) / 5 - 1 < -radius)
    assert rejection <= ALPHA < HALF and -1 < -radius
    assert -2 * 0.45 < -radius <= 0  # unbudgeted calibration bias
    for t in (-3, 0, 3):
        q = exp(t) / (exp(t) + exp(-t))
        assert 4 * q * (1 - q) <= 1
    print(f"IV size={size} power={power} k14={relaxed} blind={blind} copied={copied} "
          f"repeat={repeated} iid={tail(12, 10)} selected={selected}")


def floor(c, p, clean, gamma=GAMMA):
    return gamma * (1-c) + max(0, (c-p)/2 if clean else c/2-p)


def test_leakage():
    atoms = [(i < 4, i % 2, i == 0) for i in range(8)]
    c = F(sum(b for b, _, _ in atoms), 8)
    p = F(sum(d for _, _, d in atoms), 8)
    risk = sum((y == 0 and not d) if b else GAMMA for b, y, d in atoms) / 8
    assert (c, p, risk) == (HALF, F(1, 8), HALF)
    assert risk == floor(c, p, False) < floor(c, p, True) == F(9, 16)
    assert sum(y for _, y, d in atoms if not d) == 4  # four out of seven
    grid = [F(i, 8) for i in range(9)]
    for c, p, clean in product(grid, grid, (True, False)):
        wrong = (c-min(c, p))/2 if clean else c/2-min(c/2, p)
        assert wrong + GAMMA*(1-c) == floor(c, p, clean) >= floor(F(1), p, clean)
        assert floor(F(1), p, clean) == ((1-p)/2 if clean else max(0, HALF-p))
    assert floor(F(0), F(0), True, 0) < HALF  # free abstention
    # Zero margin admits equality under the null. A positive margin excludes it.
    def certify(lower, upper, risk_upper, cap, margin):
        return lower >= HALF and risk_upper <= floor(upper, cap, True) - margin

    assert certify(F(1), F(1), HALF, F(0), 0)
    assert not certify(F(1), F(1), HALF, F(0), ALPHA)
    assert not certify(F(0), F(0), GAMMA, F(0), 0)
    # Substituting the lower coverage endpoint falsely certifies a balanced null.
    assert not certify(HALF, F(1), HALF, F(0), ALPHA)
    assert certify(HALF, HALF, HALF, F(0), ALPHA)
    # A label-dependent correction on every negative atom separates the forced floors.
    assert floor(F(1), HALF, False) == 0 < floor(F(1), HALF, True) == F(1, 4)
    print("X coupling C=1/2 p=1/8 risk=1/2 clean=9/16")


def interval(k, n):
    if not n:
        return (0, 1), None

    def lower(j):
        if j == 0:
            return 0
        lo, hi = 0., 1.
        for _ in range(60):
            mid = (lo + hi) / 2
            if tail(n, j, mid) < ALPHA / 2:
                lo = mid
            else:
                hi = mid
        return lo

    return (lower(k), 1-lower(n-k)), F(k, n)


def test_outward_rounding():
    # Isolated patch fixtures, n=3. Check both tails against binary64 alpha
    # and verify that the immediately inward neighbors fail independently.
    target = F(0.05) / 2
    upper, lower = 0.7075982261787135, 0.29240177382128657
    assert (1-F(upper))**3 <= target < (1-F(nextafter(upper, 0)))**3
    assert F(lower)**3 <= target < F(nextafter(lower, 1))**3
    # Cancellation in the reflected lower endpoint can cost many ULPs.
    x = 9.617743012334235e-06
    assert tail(52, 1, F(x)) <= F(0.001)/2 < tail(52, 1, F(nextafter(x, 1)))


def inward(n, k, x, lower, alpha):
    """Compare binary64 endpoints to the exact binomial tails by integer sums."""
    if (lower and k == 0) or (not lower and k == n):
        return False
    p, d = F(x).as_integer_ratio()
    indices = range(k, n+1) if lower else range(k+1)
    numerator = sum(comb(n, j) * p**j * (d-p)**(n-j) for j in indices)
    return F(numerator, d**n) > F(alpha)/2


def test_live_intervals():
    root = Path(__file__).resolve().parents[2]
    # The old n=3 endpoints are exact rationals in Paper10.inward_rounding.
    witness = (root / "lean/QICNLean/QICNPaper10Certification.lean").read_text(encoding="utf8")
    statement = witness.split("theorem inward_rounding :", 1)[1].split(":= by", 1)[0]
    for var, x in (("u", 0.7075982261787134), ("l", 0.2924017738212866), ("α", 0.05)):
        p, d = x.as_integer_ratio()
        assert f"let {var} : ℝ := {p} / {d}" in statement
    assert inward(3, 0, 0.7075982261787134, False, 0.05)
    assert inward(3, 3, 0.2924017738212866, True, 0.05)
    node = """
    const {clopperPearson} = require('./scripts/lib/independent-block-inference.js');
    const pairs = [];
    for (const alpha of [0.05, 0.01, 0.001]) {
      for (let n = 1; n <= 64; ++n) for (let k = 0; k <= n; ++k) {
        const {lower, upper} = clopperPearson(k, n, alpha);
        pairs.push([lower, upper]);
      }
    }
    console.log(JSON.stringify(pairs));
    """
    pairs = json.loads(subprocess.check_output(["node", "-e", node], cwd=root))
    grid = ((n, k, a) for a in (0.05, 0.01, 0.001) for n in range(1, 65) for k in range(n+1))
    assert len(pairs) == 6432
    small = lower_errors = upper_errors = 0
    for (n, k, a), (lo, hi) in zip(grid, pairs, strict=True):
        assert 0 <= lo <= hi <= 1
        assert (k != 0 or lo == 0) and (k != n or hi == 1)
        lower_errors += inward(n, k, lo, True, a)
        upper_errors += inward(n, k, hi, False, a)
        if a == 0.05 and n <= 32:
            small += 1
            assert lower_errors == upper_errors == 0
    assert small == 560 and lower_errors == upper_errors == 0
    return {"baseline_intervals": small, "expanded_intervals": len(pairs),
            "inward_deviations": lower_errors + upper_errors}


def test_intervals():
    assert interval(0, 0) == ((0, 1), None)
    # Independent nonidentical deterministic flags have M=1 with probability one.
    assert mass(2, 1, HALF) == HALF < 1
    # Exact binary64 fixtures emitted by independent-block-inference.js (Node 22).
    # An inward endpoint violates the tail equation even at the supplied float alpha.
    hi, lo = F(0.7075982261787134), F(0.2924017738212866)
    assert (1-hi)**3 == lo**3 > F(0.05)/2 > ALPHA/2
    assert (1-hi)**3 - F(0.05)/2 < F(1, 10**17)
    assert abs(interval(0, 4)[0][1] - (1-float(ALPHA/2)**0.25)) < 1e-14
    # A blind flag misses every leak, even its upper endpoint can be too low.
    assert interval(0, 64)[0][1] < F(1, 8)
    for c, e in product((F(0), HALF, F(1)), repeat=2):
        weights = []
        for m in range(6):
            for k in range(m+1):
                w = mass(5, m, c)*mass(m, k, e)
                assert w == comb(5, k)*comb(5-k, m-k)*(c*e)**k*(c*(1-e))**(m-k)*(1-c)**(5-m)
                weights.append(w)
        assert sum(weights) == 1
        ranks = [sum(v for v in weights if v <= w) for w in weights]
        for a in set(ranks):
            assert sum(w for w, r in zip(weights, ranks) if r <= a) <= a
    # Strict tie handling would assign rank zero to both equiprobable outcomes.
    tied = [HALF, HALF]
    strict = [sum(v for v in tied if v < w) for w in tied]
    assert sum(w for w, r in zip(tied, strict) if r <= ALPHA) == 1 > ALPHA
    for c, e in product((F(i, 4) for i in range(5)), repeat=2):
        failure = F(0)
        for m in range(6):
            for k in range(m+1):
                ci, ei = interval(m, 5)[0], interval(k, m)[0]
                corners = [GAMMA*(1-x)+x*y for x, y in product(ci, ei)]
                if ci[0] <= c <= ci[1] and ei[0] <= e <= ei[1]:
                    assert min(corners) <= GAMMA*(1-c)+c*e <= max(corners)
                else:
                    failure += mass(5, m, c)*mass(m, k, e)
        assert failure <= 2*ALPHA


def test_permutation():
    assignments = list(combinations(range(4), 2))
    errors = sorted(2-len(set(a) & {0, 1}) for a in assignments)
    risks = [(k+2*GAMMA)/4 for k in errors]
    assert errors == [0, 1, 1, 1, 1, 2] and sum(risks)/6 == F(5, 8)
    assert F(risks.count(min(risks)), 6) == F(1, 6)
    # Both positives fixed in the first stratum: only one admissible assignment.
    legal = [a for a in assignments if len(set(a) & {0, 1}) == 2]
    assert legal == [(0, 1)] and len(legal) < len(assignments)
    assert F(sum(a == (0, 1) for a in legal), len(legal)) == 1
    print(f"X errors={errors} mean=5/8 inclusive=1/6 stratified=1")


def precision(n, r):
    a = np.zeros((n, n), dtype=object)
    a[0, 0] = 1-r*r
    for i in range(1, n):
        row = np.zeros(n, dtype=object)
        row[i-1:i+1] = [-r, 1]
        a += np.outer(row, row)
    return a


def test_ar1():
    def q(x, r=HALF, initial=True):
        return initial*(1-r*r)*x[0]**2 + sum((b-r*a)**2 for a, b in zip(x, x[1:]))

    def ratio(a, b, **kwargs):
        return (q(b, **kwargs)-q(a, **kwargs))*HALF

    first, second = ((1, 1), (1, -HALF)), ((2, 1), (0, 1))
    assert ratio(*first) == F(3, 8) and ratio(*first, r=0) == -F(3, 8)
    assert ratio(*second) == -1 and ratio(*second, initial=False) == HALF
    for r in (HALF, -HALF, F(0)):
        for n in range(1, 9):
            a = precision(n, r)
            inverse = np.array([[r**abs(i-j)/(1-r*r) for j in range(n)] for i in range(n)])
            assert np.array_equal(a @ inverse, np.eye(n, dtype=int))
            b = a.copy()
            det = F(1)
            for i in range(n):
                assert b[i, i] > 0
                det *= b[i, i]
                for j in range(i+1, n):
                    b[j] -= (b[j, i]/b[i, i])*b[i]
            assert det == 1-r*r
            assert np.isclose(np.linalg.det(a.astype(float)), float(det))
    for r, expected in ((HALF, F(4, 5)), (F(0), F(2, 3))):
        weights = precision(3, r).sum(axis=0)
        assert (weights[0]+weights[2])/sum(weights) == expected
    assert precision(1, HALF)[0, 0] != 1
    singular = np.ones((3, 2))
    assert np.linalg.matrix_rank(singular) < 2
    assert np.array_equal(singular @ [1, 0], singular @ [0, 1])
    print("X AR1 ratios=3/8,-3/8,-1,1/2 GLS=4/5 OLS=2/3 det+inverse n=1..8")


if __name__ == "__main__":
    if not __debug__:
        raise SystemExit("Assertions required")
    test_protocol()
    test_campaign()
    test_leakage()
    test_outward_rounding()
    test_intervals()
    test_permutation()
    test_ar1()
    print(json.dumps({"verdict": "PAPER4_PAPER10_PYTHON_PASS", "synthetic_only": True,
                      **test_live_intervals(), "external_support_certified": False,
                      "external_holdout_used": False, "human_review_signed": False}))
