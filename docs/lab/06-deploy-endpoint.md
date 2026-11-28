# Step 06: Deploy the managed online endpoint

[← 05 Train and register](05-train-and-register.md) · Next: [07 – CI/CD →](07-cicd-github-actions.md)

**Goal:** the champion model behind an HTTPS endpoint that only accepts **Microsoft Entra ID tokens** (no static keys), running as a dedicated managed identity. **Time:** 30 minutes. **Cost:** the endpoint bills per hour from now. See Step 12.1 to pause it.

```bash
cd ~/projects/E2E-ML-PROJECT && source scripts/lab_env.sh
echo "$ENDPOINT_NAME"; echo "$ENDPOINT_IDENTITY_ID"     # both must be filled in
```

## 6.1 Create the endpoint

`deploy/endpoint.yml` references the identity as `${{env.ENDPOINT_IDENTITY_ID}}`. Write a local copy with your real identity ID filled in (this file is git-ignored), then create the endpoint with **your** name:

```bash
sed "s|\${{env.ENDPOINT_IDENTITY_ID}}|${ENDPOINT_IDENTITY_ID}|" deploy/endpoint.yml > deploy/endpoint.local.yml
grep resource_id deploy/endpoint.local.yml      # must show /subscriptions/.../id-nakoba-endpoint-dev

az ml online-endpoint create \
  --file deploy/endpoint.local.yml \
  --name "$ENDPOINT_NAME" \
  -g "$RG" -w "$WS"
```

✅ **Expected (2–5 min):** JSON with `"auth_mode": "aad_token"`, `"provisioning_state": "Succeeded"` and an `identity` of type `user_assigned`.

## 6.2 Deploy the champion behind it

```bash
az ml online-deployment create \
  --file deploy/deployment.yml \
  --endpoint-name "$ENDPOINT_NAME" \
  --all-traffic \
  -g "$RG" -w "$WS"
```

`deploy/deployment.yml` pins **model `nakoba-escalation-risk:1`** and **environment `nakoba-train-env:3`**, and uses `src/score.py` as the scoring script on one `Standard_DS2_v2` instance.

✅ **Expected (10–15 min):** `"provisioning_state": "Succeeded"`. Then check traffic:

```bash
az ml online-endpoint show -n "$ENDPOINT_NAME" -g "$RG" -w "$WS" --query traffic
```

```json
{
  "champion": 100
}
```

**If it fails**, read the container logs before changing anything:

```bash
az ml online-deployment get-logs --name champion --endpoint-name "$ENDPOINT_NAME" -g "$RG" -w "$WS" --lines 100
```

## 6.3 Call it

A ready-made request is in `deploy/sample-request.json` (a real file, because Windows Azure CLI can't read Git Bash's `<(...)` process substitution):

```bash
az ml online-endpoint invoke \
  --name "$ENDPOINT_NAME" \
  --request-file deploy/sample-request.json \
  -g "$RG" -w "$WS"
```

✅ **Expected** (it may be printed as a JSON string with escaped quotes; that's normal):

```json
{"predictions": [{"claim_id": "CLM-TEST-001", "escalation_risk_score": 0.69..., "high_risk": true,
  "top_weighted_factors": ["telemetry_fault_codes_30d", "prior_claims_same_vin", "vehicle_age_months", "component_historical_failure_severity", "mileage_at_claim"]}]}
```

Try changing the request: set `"telemetry_fault_codes_30d": 0` and `"prior_claims_same_vin": 0` and call again. The risk score should drop.

## 6.4 Prove it's protected

```bash
SCORING_URI=$(az ml online-endpoint show -n "$ENDPOINT_NAME" -g "$RG" -w "$WS" --query scoring_uri -o tsv)
echo "$SCORING_URI"

# Without a token: rejected
curl -s -o /dev/null -w "no token -> HTTP %{http_code}\n" -X POST "$SCORING_URI" \
  -H "Content-Type: application/json" --data @deploy/sample-request.json

# With your Entra ID token: accepted
TOKEN=$(az account get-access-token --resource https://ml.azure.com --query accessToken -o tsv)
curl -s -X POST "$SCORING_URI" -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" --data @deploy/sample-request.json; echo
```

✅ **Expected:** `no token -> HTTP 401`, then the prediction JSON.

That's `auth_mode: aad_token`: no static key exists that could leak.

**Studio check:** **Endpoints** → your endpoint → **Details** (traffic 100% champion), **Test** tab (paste the sample request), **Logs**, **Monitoring** (requests and latency).

## ✅ Checkpoint

- [ ] Endpoint `nakoba-escalation-risk-ep-<suffix>` Succeeded, `aad_token` auth
- [ ] Deployment `champion` Succeeded, traffic `{"champion": 100}`
- [ ] `invoke` returns a prediction with `escalation_risk_score`
- [ ] Without a token: HTTP 401

Stuck? [Troubleshooting → Step 06](13-troubleshooting.md#step-06-deploy-endpoint).

Next: [07 – CI/CD with GitHub Actions →](07-cicd-github-actions.md)
