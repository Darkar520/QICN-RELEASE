"""Exact rational upper bound for the induced peak gain of a Lur'e loop."""

from fractions import Fraction


def rational(value):
    return value if isinstance(value, Fraction) else Fraction(str(value))


def matrix(rows):
    result = tuple(tuple(map(rational, row)) for row in rows)
    if not result or not result[0] or any(len(row) != len(result[0]) for row in result):
        raise ValueError("matrix must be nonempty and rectangular")
    return result


def multiply(left, right):
    if len(left[0]) != len(right):
        raise ValueError("incompatible matrix ports")
    return tuple(
        tuple(sum(a * b for a, b in zip(row, column)) for column in zip(*right))
        for row in left
    )


def infinity_norm(value):
    return max(sum(map(abs, row)) for row in value)


def certify(A, B, C, direct, stop_weights, *, search_power=64, impulse_terms=64):
    """Certify all times in infinity norm, using a rigorous omitted tail.

    D multiplies the external input in the caller's model. It does not
    feed the nonlinear return port directly into the measured output.
    Input/output coordinates and the port coefficients must share units.
    """
    A, B, C, direct, stop_weights = map(matrix, (A, B, C, direct, stop_weights))
    ny, nw = len(C), len(B[0])
    if (
        len(A) != len(A[0]) or len(B) != len(A) or len(C[0]) != len(A)
        or len(direct) != nw or len(direct[0]) != ny
        or len(stop_weights) != nw or len(stop_weights[0]) % ny
        or search_power < 1 or impulse_terms < 1
    ):
        raise ValueError("invalid Lur'e port dimensions or power horizon")
    identity = tuple(tuple(Fraction(i == j) for j in range(len(A))) for i in range(len(A)))
    power = identity
    residue_norms = [Fraction(1)]
    for m in range(1, search_power + 1):
        power = multiply(power, A)
        q = infinity_norm(power)
        if q < 1:
            break
        residue_norms.append(q)
    else:
        return {"approved": False, "reason": "PLANT_CONTRACTION_NOT_CERTIFIED"}

    term = identity
    prefix = Fraction()
    for _ in range(impulse_terms):
        prefix += infinity_norm(multiply(multiply(C, term), B))
        term = multiply(term, A)
    tail = (
        infinity_norm(multiply(C, term)) * infinity_norm(B)
        * sum(residue_norms) / (1 - q)
    )
    gamma = prefix + tail
    # Each trajectory stop has gain at most 2 for common initialized play.
    port_gain = max(
        sum(map(abs, d)) + 2 * sum(map(abs, w))
        for d, w in zip(direct, stop_weights)
    )
    product = gamma * port_gain
    return {
        "approved": product < 1,
        "reason": "STRICT_MARGIN" if product < 1 else "SMALL_GAIN_MARGIN_VIOLATED",
        "power": m,
        "q_power": q,
        "finite_impulse_sum": prefix,
        "omitted_tail_bound": tail,
        "gamma_G_upper": gamma,
        "L_phi_upper": port_gain,
        "gain_product_upper": product,
        "margin_lower": 1 - product,
        "scope": "INCREMENTAL_PEAK_GAIN_WITH_EXPLICIT_INITIAL_MEMORY",
    }


if __name__ == "__main__":
    from argparse import ArgumentParser
    from json import dumps, load
    from pathlib import Path

    parser = ArgumentParser(description=__doc__)
    parser.add_argument("plant", type=Path)
    args = parser.parse_args()
    try:
        with args.plant.open(encoding="utf-8") as file:
            plant = load(file, parse_float=str)
        receipt = certify(**plant)
    except (OSError, TypeError, ValueError, ZeroDivisionError) as error:
        receipt = {"approved": False, "reason": "INVALID_PLANT_CERTIFICATE_INPUT",
                   "detail": str(error)}
    receipt["external_support_certified"] = False
    print(dumps(receipt, default=str, indent=2))
    raise SystemExit(0 if receipt["approved"] else 2)
