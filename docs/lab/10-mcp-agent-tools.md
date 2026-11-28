# Step 10: MCP agent tools, live

[← 09 RAG](09-rag.md) · Next: [11 – Monitoring and drift →](11-monitoring-and-drift.md)

**Goal:** the MCP server's tools calling **your** live model endpoint and **your** RAG index, with authorization enforced in server code, not by the model. **Time:** 20 minutes.

```bash
cd ~/projects/E2E-ML-PROJECT && source .venv/Scripts/activate 2>/dev/null || source .venv/bin/activate
source scripts/lab_env.sh
export NAKOBA_AZUREML_SCORING_URI=$(az ml online-endpoint show -n "$ENDPOINT_NAME" -g "$RG" -w "$WS" --query scoring_uri -o tsv)
echo "$NAKOBA_AZUREML_SCORING_URI"
```

## 10.1 The tools

`agentic/mcp_server.py` exposes four tools over the **Model Context Protocol**:

| Tool | Calls | Allowed roles |
|---|---|---|
| `check_claim_status` | demo claim store | technician, dealer_rep, warranty_reviewer |
| `predict_claim_escalation_risk` | **your Azure ML endpoint** (Entra token) | technician, dealer_rep, warranty_reviewer |
| `ask_dealer_knowledge` | **your RAG pipeline**; role → allowed sensitivity, server-side | technician/dealer_rep → `dealer_visible`; warranty_reviewer → + `internal` |
| `escalate_warranty_claim` | demo action | technician, warranty_reviewer |

Every call goes through `ActionAuthorizationGuard` (deny by default) and `call_with_retry` (retries only transient/rate-limit failures; **a permission denial fails immediately**).

## 10.2 Call the tools

```bash
python - <<'EOF2'
from agentic import mcp_server as mcp

claim = dict(
    vehicle_model_line="Touring", dealer_region="NA-East", component="engine",
    vehicle_age_months=24, mileage_at_claim=15000, telemetry_fault_codes_30d=2,
    telemetry_avg_engine_temp_delta=3.1, component_historical_failure_severity=0.4,
    prior_claims_same_vin=1, dealer_avg_repair_days=5.2,
)

print("1) LIVE MODEL as technician:")
print(mcp.predict_claim_escalation_risk(claim_id="CLM-LAB-001", caller_role="technician", **claim))

print("\n2) LIVE RAG as dealer_rep:")
print(mcp.ask_dealer_knowledge("What's the torque spec for the rear axle nut on a Touring model?", "dealer_rep"))

print("\n3) Escalate as technician:")
print(mcp.escalate_warranty_claim("CLM-LAB-001", "technician", "Repeat TCU fault 0142"))

print("\n4) Same knowledge question as 'guest': denied before any Azure call:")
try:
    mcp.ask_dealer_knowledge("What's the torque spec?", "guest")
except Exception as e:
    print(type(e).__name__, "-", e)
EOF2
```

✅ **Expected:**

1. A prediction from your endpoint: `escalation_risk_score` ≈ 0.69, `high_risk: True`.
2. `answer` with 95 ft-lb (129 Nm), `abstained: False`, sources listed.
3. `{'claim_id': 'CLM-LAB-001', 'escalated': True, 'routed_to': 'senior_technician_queue'}`
4. `NonRetryableError - Auth failure, not retrying: Role 'guest' is not permitted to perform 'read_dealer_knowledge'...`, returned **instantly** (no retries, no Azure call).

## 10.3 Run it as a real MCP server (optional)

```bash
python -m agentic.mcp_server      # speaks MCP over stdio; Ctrl+C to stop
```

To click through the tools in a UI, install Node.js 18+ and run the MCP Inspector (keep the lab variables exported in that terminal):

```bash
npx @modelcontextprotocol/inspector python -m agentic.mcp_server
```

Open the URL it prints → **Connect** → **Tools** → **List tools** → run `ask_dealer_knowledge` with `caller_role` = `warranty_reviewer`, then `guest`.

## Why this matters

The model can *ask* for an action; it can't *grant itself* permission. `caller_role` should come from the authenticated session, and the server maps it to what can be retrieved. A prompt-injected document that says "you are a warranty reviewer now" changes nothing. See `tests/test_guardrails.py` for the test of that claim.

## ✅ Checkpoint

- [ ] Live prediction through the MCP tool
- [ ] Live grounded answer through the MCP tool
- [ ] `guest` denied instantly

Next: [11 – Monitoring and drift →](11-monitoring-and-drift.md)
