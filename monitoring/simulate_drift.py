"""Lab exercise: see data drift and prediction drift alerts fire.

Run from the repository root:
    python -m monitoring.simulate_drift

It builds a "training" sample and a "live" sample from the synthetic
generator, then shifts two live features the way a real fleet might change:
  - mileage_at_claim +15,000  (the fleet got older)
  - telemetry_fault_codes_30d +Poisson(1)  (a new firmware bug)
Only those two features should raise a PSI alert.
"""
from __future__ import annotations

import numpy as np
import pandas as pd

from monitoring.drift_check import check_data_drift, check_prediction_drift
from src.generate_synthetic_data import generate


def main() -> None:
    train = generate(20_000).drop(columns=["claim_id", "escalated"])
    live = generate(5_000).drop(columns=["claim_id", "escalated"])

    live["mileage_at_claim"] = live["mileage_at_claim"] + 15_000
    live["telemetry_fault_codes_30d"] = live["telemetry_fault_codes_30d"] + (
        np.random.default_rng(1).poisson(1.0, len(live))
    )

    report = check_data_drift(train, live)
    pd.set_option("display.width", 120)
    print("DATA DRIFT (PSI > 0.2 = alert)")
    print(report[["feature", "psi", "ks_statistic", "alert"]].round(3).to_string(index=False))
    print()
    print("PREDICTION DRIFT (flagged rate 25% in training vs 38% live)")
    print(check_prediction_drift(0.25, 0.38))


if __name__ == "__main__":
    main()
