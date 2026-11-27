"""Run the complete Phase 5 computational bank and emit a portable receipt."""

import json

from validation_bank import (
    double_integrator, historical_diagnostics, oscillator, prospective_curves,
    statistical_validation, synthetic_port_case,
)


def run():
    return {
        "schema": "qicn.paso5.v2.validation.v1",
        "external_support_certified": False,
        "double_integrator": double_integrator(),
        "oscillator": oscillator(),
        "closed_loop_gain": synthetic_port_case(),
        "statistical_validation": statistical_validation(),
        "historical_diagnostics": historical_diagnostics(),
        "prospective_curves": prospective_curves(),
    }


if __name__ == "__main__":
    print(json.dumps(run(), indent=2, default=str, allow_nan=False))
