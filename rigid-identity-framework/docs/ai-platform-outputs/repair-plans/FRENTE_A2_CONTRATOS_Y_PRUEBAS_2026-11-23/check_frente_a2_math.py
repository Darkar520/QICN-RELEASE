"""Reproduce rational instances of the A2 model, bounds and interventions."""

from fractions import Fraction as Q
from itertools import product
import json


def prefix_model():
    """Compare projection in the codomain with the ambient commutator."""
    probe_shift = Q(1, 16 * 3**7)
    checked = 0

    def truncate(bits, depth):
        return bits[:depth] + tuple(i % 2 for i in range(depth, len(bits)))

    def native(bits, probe, write):
        # A neutral command at phase zero and zero pre-step memory.
        phase = probe_shift if bits[probe] == probe % 2 else Q(0)
        output = [0] + [1 - bit for bit in bits[:-1]]
        output[write] = 1
        return phase, tuple(output)

    for depth in (7, 8, 9):
        for prefix in product((0, 1), repeat=depth + 1):
            tape = prefix + (0, 1)
            retained = truncate(tape, depth)
            for probe, write in ((2, 6), (6, 2)):
                phase, ambient = native(tape, probe, write)
                model_phase, model_ambient = native(retained, probe, write)
                assert phase == model_phase
                assert truncate(ambient, depth) == truncate(model_ambient, depth)
                checked += 1

    depth = 7
    tape = tuple(i % 2 for i in range(depth + 3))
    changed = list(tape)
    changed[depth - 1] = 1 - changed[depth - 1]
    _, ambient = native(tuple(changed), 6, 2)
    projected = truncate(ambient, depth)
    difference = sum(
        Q(2, 3 ** (i + 1)) * abs(a - b)
        for i, (a, b) in enumerate(zip(ambient, projected))
    )
    assert difference == Q(2, 3**8)
    p0, _ = native(tape, 6, 2)
    p1, _ = native(tuple(changed), 6, 2)
    assert truncate(tape, 6) == truncate(tuple(changed), 6)
    assert abs(p0 - p1) / 2 == Q(1, 32 * 3**7)

    gain, defect = Q(9, 16), Q(1, 64)
    state, model = Q(1, 8), Q(0)
    for n in range(1, 9):
        command = Q((-1)**n, 8)
        state = gain * state + command + defect
        model = gain * model + command
        assert state - model == gain**n / 8 + defect * (1 - gain**n) / (1 - gain)
    for k in (1, 4, 16):
        radius = Q(1, 2 * k)
        assert 2 * k * radius == 1 and 2 * k * (radius / 2) < 1
    # The asymmetric D epoch can add a head flip and a write at site four.
    epoch_jump_lower = Q(2, 3) + Q(2, 27) + Q(2, 81)
    assert Q(3, 4) < epoch_jump_lower <= 1 < Q(5, 4)
    return {
        "retained_updates_checked": checked,
        "projected_defect": "0",
        "depth_7_ambient_defect": str(difference),
        "omitted_probe_lower_bound": str(probe_shift/2),
        "tracking_tests": 8,
        "epoch_jump_lower_control": str(epoch_jump_lower),
    }


def small_gain():
    """Check stability, invariance and the feedback-on integration bound."""
    epsilon, eta, a2 = Q(1, 128), Q(1, 64), Q(1, 4)
    gain_core, gain_port = Q(1, 2), Q(105, 128)
    cross_from_port, cross_from_core = 4 * epsilon, 2 * eta
    assert a2 * epsilon <= cross_from_port
    assert cross_from_port * cross_from_core <= Q(1, 1024)
    assert cross_from_port * cross_from_core < (1 - gain_core) * (1 - gain_port)
    row_sum = max(gain_core + cross_from_port, gain_port + cross_from_core)
    assert row_sum == Q(109, 128) < Q(7, 8)
    assert Q(489, 512) + eta == Q(497, 512) < 1
    assert Q(57, 32) + eta == Q(115, 64) < 2
    assert Q(35, 64) * a2 + epsilon * a2 / 2 < a2

    port_washout_gain = Q(3, 8)
    perturbation_per_trial = eta / 4 / (1 - port_washout_gain)
    washout_discrepancy = port_washout_gain**6 / 2
    assert perturbation_per_trial == Q(1, 160)
    assert washout_discrepancy == Q(729, 524288)
    clean_gap = Q(1, 32) - washout_discrepancy - 2 * perturbation_per_trial
    assert clean_gap > Q(1, 64)
    comparison_lower = min(Q(1, 384), Q(1, 2 * 3**9), Q(1, 128))
    assert comparison_lower == Q(1, 39366)
    assert comparison_lower / 2 == Q(1, 78732)
    return {
        "row_sum": str(row_sum),
        "feedback_on_port_contrast_lower": str(clean_gap),
        "infimal_comparator_error_lower": str(comparison_lower),
        "strict_integration_certificate": str(comparison_lower / 2),
    }


def world_pulse():
    """Track pulse delays and propagate an interval for the sine contribution."""
    h, eta = Q(1, 4), Q(1, 64)
    alpha, beta = Q(1, 8), Q(1, 4)

    def trace(epsilon, sign, injected_sensing, world_pulse_value):
        phase = body = world = Q(0)
        states = [(phase, body, world)]
        for t in range(4):
            # Phase is zero at the sensor before the first two updates.
            # At the last update the new body value cannot affect its world output.
            sensed_phase = injected_sensing if t == 2 else Q(0)
            phase, body, world = (
                epsilon * sign * world,
                alpha * body + beta * sign * world + sensed_phase,
                alpha * world + beta * sign * body + (world_pulse_value if t == 0 else 0),
            )
            states.append((phase, body, world))
        return states

    epsilon = Q(1, 128)
    phase_gap = epsilon * h
    assert phase_gap == Q(1, 512)
    # For x=2*pi*|phase_gap| use 6*|phase_gap| < x < 8*|phase_gap|.
    sine_lower = 6 * phase_gap - (8 * phase_gap)**3 / 6
    sine_upper = 8 * phase_gap
    assert 0 < sine_lower < sine_upper < 1
    for sign in (-1, 1):
        no_sensing = trace(epsilon, sign, Q(0), h)
        sham = trace(epsilon, sign, Q(0), Q(0))
        no_return = trace(Q(0), sign, Q(0), h)
        assert no_sensing[1][0] == sham[1][0] == 0
        assert no_sensing[2][0] - sham[2][0] == sign * phase_gap
        assert all(state[0] == 0 for state in no_return)
        for sine in (sine_lower, sine_upper):
            contribution = eta * sign * sine
            feedback = trace(epsilon, sign, contribution, h)
            assert feedback[:3] == no_sensing[:3]
            assert feedback[3][1] - no_sensing[3][1] == contribution != 0
            assert feedback[3][2] == no_sensing[3][2]
            assert feedback[4][2] - no_sensing[4][2] == beta * sign * contribution != 0
    return {"absolute_phase_effect_at_t_plus_2": str(phase_gap),
            "return_ablation_phase_effect": "0", "strict_readout_error_per_arm": "1/2048"}


if __name__ == "__main__":
    print(json.dumps({
        "scope": "Exact rational synthetic controls of the A2 models",
        "A2.1": prefix_model(),
        "A2.2_stability": small_gain(),
        "A2.2_intervention": world_pulse(),
    }, indent=2))
