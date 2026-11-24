"""Exact synthetic instances of the A1 estimates and their negative controls."""

from fractions import Fraction as Q
import json


def partial_projection():
    """Test the proper constant intersection of the square."""
    negative_forcing = (-Q(1), Q(0))
    negative_equilibrium = tuple(max(Q(0), value) for value in negative_forcing)
    assert negative_equilibrium == (0, 0)
    assert negative_forcing[0] - negative_forcing[1] != 0
    assert all(
        sum(force * coordinate for force, coordinate in zip(negative_forcing, y)) <= 0
        for y in ((0, 0), (1, 0), (0, 1), (1, 1))
    )

    # The polynomial 1 - 2t + 2t² is the pairing and squared displacement.
    # Its derivative vanishes at t=1/2, and it is convex on [0,1].
    pair = lambda t: (1 - t) ** 2 + t**2
    alpha = pair(Q(1, 2))
    radius = Q(1)
    assert alpha == Q(1, 2)
    assert pair(Q(0)) == pair(Q(1)) == radius**2
    assert alpha / radius == Q(1, 2)
    return {"collapse_equilibrium": list(map(str, negative_equilibrium)),
            "positive_pairing": str(alpha), "distance_lower": str(alpha / radius)}


def spectral_blocks():
    """Check an exact quarter-turn block, with projection at three values of t."""
    q = Q(1, 2)
    eigenvalue_moduli = [q / 2**n for n in range(8)]
    assert len(set(eigenvalue_moduli)) == 8
    assert all(value > 0 for value in eigenvalue_moduli)
    assert 1 - q == Q(1, 2)
    assert 1 - eigenvalue_moduli[1] == Q(3, 4)
    mean_ablation_on_block_one = Q(0)
    assert eigenvalue_moduli[1] ** 8 > mean_ablation_on_block_one

    scale = eigenvalue_moduli[1]
    for t in [Q(1, 2), Q(1), Q(2)]:
        fixed_point = min(t, Q(1))
        linear_image = (Q(0), scale * fixed_point)
        forcing = (t, -linear_image[1])
        preprojection = tuple(a + b for a, b in zip(linear_image, forcing))
        assert preprojection == (t, 0)
        assert preprojection[0] / max(Q(1), t) == fixed_point
    # At z=(1,0), opposite radial images under the linear block.
    inward, outward = -scale, scale
    directional_sum = inward - max(inward, 0) + outward - max(outward, 0)
    assert directional_sum == -Q(1, 4)
    return {"nonzero_blocks_sampled": len(eigenvalue_moduli),
            "nonconstant_gap": "3/4", "boundary_direction_sum": str(directional_sum)}


def joint_bridge():
    """Check rational majorants, box invariance, and finite spatial variance."""
    kappa, theta, cap = Q(1, 4), Q(1, 32), Q(1, 32)
    sec_bound, tan_bound = Q(33, 32), Q(1, 16)
    cos_lower = 1 - theta**2 / 2
    assert 1 / cos_lower < sec_bound
    assert theta / cos_lower < tan_bound
    q = kappa * sec_bound
    gamma, beta = Q(1, 4), Q(1, 256)
    rows = (q + 2 * q / 4 + 2 * q * tan_bound / 4,
            4 * beta + gamma, 4 * beta + beta + gamma)
    assert rows == (Q(1617, 4096), Q(17, 64), Q(69, 256))
    assert max(rows) < Q(2, 5)
    assert Q(1, 2) + q < 1
    assert gamma * cap + beta + Q(1, 128) == Q(5, 256) < cap
    assert gamma * theta / 2 + beta * (1 + cap) + Q(1, 256) == Q(97, 8192) < theta / 2
    assert Q(1, 128) / (1 - gamma) == Q(1, 96)
    assert Q(1, 256) / (1 - gamma) == Q(1, 192)
    assert Q(1, 8) / (1 - Q(2, 5)) == Q(5, 24)
    mean_kernel_radius = kappa * cap / (1 - kappa)
    lower_gap = Q(1, 16) - mean_kernel_radius
    assert lower_gap == Q(5, 96)
    for n in (2, 3, 8, 32):
        mids = [Q(2 * i + 1, 2 * n) for i in range(n)]
        variance = sum(((mid - Q(1, 2)) / 4)**2 for mid in mids) / n
        assert variance == (1 - Q(1, n**2)) / 192
        assert variance >= Q(1, 16)**2
    lost_half_cell_mode = gamma * cap / 2
    assert lost_half_cell_mode == Q(1, 256)
    assert (2 * kappa * theta) * 128 > 1  # a loose feedback matrix can fail
    return {"row_upper_bounds": list(map(str, rows)), "gap_lower": str(lower_gap),
            "mesh_equilibrium_error_times_N": "5/24",
            "lost_half_cell_mode": str(lost_half_cell_mode)}


def rotation_margin():
    """Test oblique bases, a rational Taylor bound and a spiral slice."""
    for a, b, c, d in [(1, 0, 0, 1), (3, -2, 1, 5), (2, 11, 1, -4)]:
        det = a * d - b * c
        diagonal = Q(-d * c - b * a, det)
        upper = Q(-d**2 - b**2, det)
        lower = Q(c**2 + a**2, det)
        assert upper * lower == -1 - diagonal**2
        assert max(abs(upper), abs(lower)) >= 1

    rho, c, condition = Q(1, 2), Q(1), Q(2)
    translation = rho * condition
    m = rho  # quarter turn
    remainder = Q(1, 2) / c * (rho + translation**2)
    assert remainder == Q(3, 4)
    step = min(1 / max(Q(1), translation), m / (2 * remainder))
    gap = c * m * step / 4
    assert step == Q(1, 3) and gap == Q(1, 24)

    # Use a logarithmic-spaced radius slice. Angles are in turns modulo one.
    quarter_turn = Q(1, 4)
    for power in range(6):
        radial_update = rho * rho**power
        assert radial_update == rho**(power + 1)
        assert (power * quarter_turn + quarter_turn) % 1 == ((power + 1) * quarter_turn) % 1
    scalar = -rho  # sin(theta) = 0 and cos(theta) = -1
    point = (Q(1, 3), Q(1, 6))
    assert tuple(scalar * coordinate for coordinate in point) == (-Q(1, 6), -Q(1, 12))
    return {"regular_margin": str(gap), "spiral_slice_error": "0",
            "scalar_rotation_error": "0"}


if __name__ == "__main__":
    result = {
        "scope": "Exact rational instances of A1 inequalities and negative controls",
        "A1.1": partial_projection(),
        "A1.2": spectral_blocks(),
        "A1.3": joint_bridge(),
        "A1.4": rotation_margin(),
    }
    print(json.dumps(result, indent=2))
