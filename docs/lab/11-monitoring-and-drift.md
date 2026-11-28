# Step 11: Monitoring and drift

[← 10 MCP](10-mcp-agent-tools.md) · Next: [12 – Tear down →](12-teardown.md)

**Goal:** understand the four monitoring layers and see drift alerts fire. **Time:** 15 minutes. **Cost:** free (runs locally).

## 11.1 Uptime ≠ model health

Read [`monitoring/layers.md`](../../monitoring/layers.md). In short:

| Layer | Question | Where you saw it in this lab |
|---|---|---|
| Infrastructure | Are the nodes healthy? | Studio → Compute / Endpoint → Monitoring |
| Application | Is the endpoint fast and error-free (p50/p95/p99)? | Endpoint → **Monitoring**; App Insights `appi-nakoba-dev` |
| Model | Is it still accurate as real outcomes arrive? | The same F1 + segment metrics the promotion gate uses |
| Business | Are flagged claims actually escalating? | A weekly outcome join (described, not built, in this repo) |

## 11.2 Simulate a fleet change

```bash
cd ~/projects/E2E-ML-PROJECT && source .venv/Scripts/activate 2>/dev/null || source .venv/bin/activate
python -m monitoring.simulate_drift
```

✅ **Expected:**

```text
DATA DRIFT (PSI > 0.2 = alert)
                              feature   psi  ks_statistic  alert
                   vehicle_age_months 0.003         0.011  False
                     mileage_at_claim 2.660         0.260   True
            telemetry_fault_codes_30d 0.948         0.356   True
      telemetry_avg_engine_temp_delta 0.003         0.012  False
component_historical_failure_severity 0.003         0.021  False
                prior_claims_same_vin 0.000         0.008  False
               dealer_avg_repair_days 0.002         0.010  False

PREDICTION DRIFT (flagged rate 25% in training vs 38% live)
{... 'delta': 0.13, 'alert': True, 'note': 'A shift this size needs data-drift and concept-drift checked ...'}
```

Only the two features the script shifted raise alerts (the fleet got older; a firmware bug added fault codes). The others stay below PSI 0.2.

## 11.3 What to do with an alert

1. **Data drift** = inputs changed. Investigate; it doesn't prove the model is wrong.
2. **Prediction drift** = the model's own output rate moved. Check data drift and recent deployments first.
3. **Concept drift** = the input→outcome relationship changed. Only visible once real outcomes arrive. Retrain, and let the **promotion gate** decide.
4. If latency or errors jump right after a release: **roll back first** (`scripts/rollback.sh`), investigate second.

## ✅ Checkpoint

- [ ] You can name the four monitoring layers
- [ ] `simulate_drift` flagged exactly `mileage_at_claim` and `telemetry_fault_codes_30d`

Next: [12 – Tear down →](12-teardown.md)
