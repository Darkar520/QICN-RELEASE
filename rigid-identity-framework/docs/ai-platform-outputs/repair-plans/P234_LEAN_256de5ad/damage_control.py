"""Exact finite probes of the infinite construction in DamageCounterexample.lean."""
from fractions import Fraction as Q
from itertools import product

BOUNDARY = ("BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · "
            "BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · "
            "external_holdout_used=false · human_review_signed=false")


def stage(tag, k, n):
    return tag, n if k is None else min(k, n)


def read(s, n):
    return Q(1, 2**s[1]) if s[1] < n else Q(0)


def limit(k):
    return Q(0) if k is None else Q(1, 2**k)


def main():
    if not __debug__:
        raise RuntimeError("Assertions required")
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
    print("cuts=65 comparisons=402 displacement=1 damage=0 visible_damage=1")
    print(BOUNDARY)


if __name__ == "__main__":
    main()
