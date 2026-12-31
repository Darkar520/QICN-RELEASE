"""Internal finite controls for the Lean statements in Papers II–IV."""
import json
import sys
from fractions import Fraction as Q
from itertools import combinations, product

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

BOUNDARY = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false"


def packet_tests():
    # Six independent comparisons, including a conditional replay requirement.
    expected = ("digest", "schema", 17, "version", "triple", (3, 4))
    checked = 0
    for replay, support, significant in product((False, True), repeat=3):
        for mask in range(64):
            observed = tuple(None if (mask >> i) & 1 else v for i, v in enumerate(expected))
            admissible = observed[:5] == expected[:5] and (not replay or observed[5] == expected[5])
            blocked = bool(mask & (63 if replay else 31))
            assert admissible * support == (support and not blocked)
            assert admissible * significant == (significant and not blocked)
            checked += 1
    return checked


def policy_tests():
    # Synthetic paired states and a common information/cost interface.
    contract = dict(plant="P", support=(0, 1, 2), decoder=(0, 1, 2),
                    rivals=("full", "off"), info=(0, 1), cap=1)
    states = np.array([0, 1], dtype=int)

    def score(arm, frozen):
        if frozen != contract or arm not in frozen["rivals"]:
            return None
        assert tuple(states) == frozen["info"]
        command = int(arm == "full")
        if command > frozen["cap"]:
            return None
        trajectory = states + command
        assert set(trajectory) <= set(frozen["support"])
        return Q(sum(frozen["decoder"][s] for s in trajectory), len(states))

    def upgrade(other=contract, delta=None, p=Q(1, 20), lower=Q(3, 4),
                eligible=True, cost=1):
        off = score("off", other)
        if off is None or not eligible or cost > contract["cap"]:
            return False
        if delta is None:
            delta = score("full", contract) - off
        return delta > 0 and p <= Q(1, 20) and delta >= 1 and lower > Q(1, 2)

    assert upgrade()
    for field in contract:
        assert not upgrade({**contract, field: None})
    for failure in (dict(delta=0), dict(delta=-1), dict(delta=Q(99, 100)),
                    dict(p=Q(51, 1000)), dict(lower=Q(1, 2)), dict(eligible=False),
                    dict(cost=2)):
        assert not upgrade(**failure)
    return len(contract) + 8


def inverse_tests():
    # Two extensions to external labels agree on every structural datum.
    states = {0, 1}
    labels = ({0: "a", 1: "b"}, {0: "b", 1: "a"})
    assert labels[0].keys() == labels[1].keys() == states
    assert all(labels[0][x] != labels[1][x] for x in states)
    assert {1 - x for x in states} == states and all(x != 1 - x for x in states)
    # Finite exact-E1 control. The only extensions are copies of the root values.
    histories = list(product((0, 1), repeat=6))
    for root in product((0, 1), repeat=2):
        stages = [{h[:1]: root[h[0]] for h in histories}]
        for n in range(2, 7):
            stages.append({h[:n]: stages[-1][h[:n-1]] for h in histories})
        assert all(stages[-1][h] == stages[0][h[:1]] for h in histories)
    return len(histories)


def stage(tag, k, n):
    return tag, n if k is None else min(k, n)


def read(s, n):
    return Q(1, 2**s[1]) if s[1] < n else Q(0)


def limit(k):
    return Q(0) if k is None else Q(1, 2**k)


def damage_tests():
    """Finite rational probes of HiddenTag, including a visible tag control."""
    shifts, hidden, visible = [], [], []
    for n in range(65):
        assert stage(0, n, n) == stage(0, None, n)
        assert limit(n) != limit(None)
        for tag, k in product((0, 1, 2), [None, *range(66)]):
            x = stage(tag, k, n)
            y = stage(tag, k, n + 1)
            assert (y[0], min(n, y[1])) == x
            assert abs(read(x, n) - read(y, n + 1)) <= Q(1, 2**n)
            assert abs(read(x, n) - limit(k)) <= Q(1, 2**n)
    for tag, k, cost in product((0, 1, 2), [None, *range(66)], (0, 1)):
        new = 1 - tag if cost and tag < 2 else tag
        # Equal second coordinates. In the weighted sup metric with discrete
        # stages and weights 2^-n the maximum is reached at stage zero.
        shifts.append(int(stage(tag, k, 0) != stage(new, k, 0)))
        before, after = stage(tag, k, 66), stage(new, k, 66)
        hidden.append(abs(read(before, 66) - read(after, 66)))
        visible.append(abs((read(before, 66) + tag) - (read(after, 66) + new)))
    assert max(shifts) == 1 and max(hidden) == 0 and max(visible) == 1
    assert len(shifts) == 402
    return dict(cuts=65, comparisons=len(shifts), displacement=max(shifts),
                damage=int(max(hidden)), visible_damage=int(max(visible)))


def ternary_tests():
    # Exact infinite tails after a finite word. Each pair is one cylinder.
    previous = None
    for cut in range(9):
        bits = cut + 1  # Stage zero reads the first bit.
        width = Q(1, 3**bits)
        left = [sum((Q(2*b, 3**(i+1)) for i, b in enumerate(w)), Q(0))
                for w in product((0, 1), repeat=bits)]
        ends = sorted(v for x in left for v in (x, x + width))
        assert len(ends) == 2 * 2**bits
        assert min(b-a for a, b in zip(ends, ends[1:])) == width
        assert all(max(abs(x + width/2 - y) for y in (x, x + width)) == width/2
                   for x in left)
        if previous is not None:
            assert width/2 == previous/3
        previous = width/2
        # The truncation is constant on each fibre but misses its upper end.
        assert max(abs((x + width) - x) for x in left) == width
        assert Q(2, 3**(bits+1)) / Q(1, 3**(bits+1)) == 2
    return 9


def witness_tests():
    # At the closed four-radius boundary both estimates can be accepted.
    for a, b, r, s in product(range(4), repeat=4):
        m = a + b + r + s
        true = (-r-a, s+b)
        observed = (-r, s)
        assert true[1] - true[0] == m
        assert observed[1] - observed[0] == m-a-b
        assert abs(observed[0]) <= r and abs(observed[1]) <= s
        assert all(y-x >= m+1-a-b > r+s
                   for x in range(true[0]-a, true[0]+a+1)
                   for y in range(true[1]+1-b, true[1]+2+b))
    # Every two-symbol encoding of three separated points has a collision.
    values = (0, 2, 5)
    for code in product((0, 1), repeat=len(values)):
        i, j = next((i, j) for i, j in combinations(range(3), 2) if code[i] == code[j])
        assert abs(values[i]-values[j]) >= 2
        for decoder in product(range(-1, 7), repeat=2):
            assert max(abs(x-decoder[q]) for x, q in zip(values, code)) >= 1
    assert all(x == float(x) for x in values)  # Real dimension one suffices here.
    return 4**4


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("Assertions must be enabled")
    print(json.dumps(dict(packet_cases=packet_tests(), policy_cases=policy_tests(),
                          histories=inverse_tests(), prefix_budgets=ternary_tests(),
                          radius_cases=witness_tests(), **damage_tests(), boundary=BOUNDARY)))
