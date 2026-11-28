import numpy as np
import pandas as pd

from monitoring.drift_check import (
    check_data_drift,
    check_prediction_drift,
    population_stability_index,
)

RNG = np.random.default_rng(7)


def test_psi_handles_count_features_with_repeated_quantiles():
    # Poisson counts repeat the same quantile values; this used to raise
    # "Bin edges must be unique" in pd.cut.
    expected = pd.Series(RNG.poisson(0.6, 5_000))
    actual = pd.Series(RNG.poisson(0.6, 5_000))
    assert population_stability_index(expected, actual) < 0.1


def test_psi_flags_a_shifted_distribution():
    expected = pd.Series(RNG.normal(0, 1, 5_000))
    shifted = pd.Series(RNG.normal(1.5, 1, 5_000))
    assert population_stability_index(expected, shifted) > 0.2


def test_data_drift_report_alerts_only_on_shifted_columns():
    train = pd.DataFrame({
        "mileage_at_claim": RNG.integers(100, 60_000, 5_000),
        "telemetry_fault_codes_30d": RNG.poisson(0.6, 5_000),
    })
    live = pd.DataFrame({
        "mileage_at_claim": RNG.integers(100, 60_000, 2_000) + 30_000,
        "telemetry_fault_codes_30d": RNG.poisson(0.6, 2_000),
    })
    report = check_data_drift(train, live).set_index("feature")
    assert bool(report.loc["mileage_at_claim", "alert"]) is True
    assert bool(report.loc["telemetry_fault_codes_30d", "alert"]) is False


def test_prediction_drift_alert_threshold():
    assert check_prediction_drift(0.25, 0.38)["alert"] is True
    assert check_prediction_drift(0.25, 0.30)["alert"] is False
