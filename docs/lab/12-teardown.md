# Step 12: Tear down

[← 11 Monitoring](11-monitoring-and-drift.md) · Next: [13 – Troubleshooting →](13-troubleshooting.md)

**Goal:** nothing left billing, and the ability to rebuild later from code. **Time:** 20 minutes (plus Azure's background deletion).

```bash
cd ~/projects/E2E-ML-PROJECT && source scripts/lab_env.sh
```

## 12.1 Pause overnight (optional): delete only the endpoint

The endpoint is the most expensive thing that runs continuously after Search. Delete it; recreate it next day with Step 06 (≈15 minutes).

```bash
az ml online-endpoint delete --name "$ENDPOINT_NAME" -g "$RG" -w "$WS" --yes
```

## 12.2 Full teardown

**1. Delete what was created outside Terraform first** (the endpoint lives in the ML control plane):

```bash
az ml online-endpoint list -g "$RG" -w "$WS" --query "[].name" -o tsv
az ml online-endpoint delete --name "$ENDPOINT_NAME" -g "$RG" -w "$WS" --yes   # if still there
```

**2. Destroy the Terraform-managed infrastructure:**

```bash
terraform -chdir=terraform plan -destroy -var-file=envs/dev.tfvars     # READ it: only rg-nakoba-dev resources
terraform -chdir=terraform destroy -var-file=envs/dev.tfvars           # type: yes
```

✅ **Expected:** `Destroy complete! Resources: 19 destroyed.`

**3. Remove anything left in the resource group**, such as objects Azure created for you (e.g. a default Log Analytics workspace):

```bash
az resource list -g "$RG" -o table          # inspect first
az group delete --name "$RG" --yes          # only if you're sure nothing in it should be kept
az group exists --name "$RG"                # → false
```

> Classic Application Insights may have created a **`DefaultResourceGroup-EUS2`** with a Log Analytics workspace. It costs little, but delete it too if nothing else of yours uses it: `az group delete --name DefaultResourceGroup-EUS2 --yes`.

**4. Remove the GitHub → Azure trust** (so the old app registration can't be used):

```bash
APP_ID=$(az ad app list --display-name "nakoba-github-actions-${NAKOBA_SUFFIX}" --query "[0].appId" -o tsv)
# remove its role assignments first, so none are left orphaned on the subscription
az role assignment list --assignee "$APP_ID" --all --query "[].id" -o tsv | xargs -r -n1 az role assignment delete --ids
az ad app delete --id "$APP_ID"
```

**5. Decide about Terraform state:**

- **Keep `rg-tfstate`** if you might rebuild (costs cents per month). Rebuilding = Steps 04–06 again.
- Delete it for zero cost: `az group delete --name rg-tfstate --yes`

**6. Disable the CD workflow** so a future push doesn't try to rebuild (repo → **Actions** → **CD** → **…** → **Disable workflow**), or `gh workflow disable CD`.

## 12.3 Rebuilding later: two gotchas

| Gotcha | Why | What to do |
|---|---|---|
| `Vault name 'kv-nakoba-dev-<suffix>' is already in use` | The Key Vault has **purge protection**: a deleted vault keeps its name for the 7-day retention period and can't be purged early | Rebuild after 7 days, or use a new `name_suffix` |
| OpenAI account name in use / soft-deleted | Cognitive Services accounts are soft-deleted | `az cognitiveservices account list-deleted -o table` then `az cognitiveservices account purge --name <name> --resource-group rg-nakoba-dev --location eastus2` |

## 12.4 Final check

Portal → **Cost Management** → **Cost analysis**, scope = your subscription, group by **Resource group**. `rg-nakoba-dev` should stop accruing from today.

## ✅ Checkpoint

- [ ] Endpoint deleted
- [ ] `terraform destroy` complete; `az group exists --name rg-nakoba-dev` → `false`
- [ ] App registration deleted
- [ ] CD workflow disabled (or state kept deliberately for a rebuild)
- [ ] Your GitHub repo is still there: that's your portfolio

Next: [13 – Troubleshooting →](13-troubleshooting.md) · [14 – Interview prep →](14-interview-prep.md)
