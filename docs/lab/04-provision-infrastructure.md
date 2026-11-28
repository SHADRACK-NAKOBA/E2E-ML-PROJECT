# Step 04: Provision the infrastructure with Terraform

[← 03 Terraform state](03-terraform-state.md) · Next: [05 – Train and register →](05-train-and-register.md)

**Goal:** the whole Azure foundation created from code in one apply. **Time:** 30–45 minutes (mostly waiting). **Cost:** AI Search starts billing now.

## 4.1 Initialise

```bash
cd ~/projects/E2E-ML-PROJECT
terraform -chdir=terraform init -backend-config=envs/dev-backend.tfbackend
```

✅ **Expected:** `Successfully configured the backend "azurerm"!` and `Terraform has been successfully initialized!`

## 4.2 Check and plan

```bash
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform validate
terraform -chdir=terraform plan -var-file=envs/dev.tfvars -out=tfplan
```

✅ **Expected:** `Success! The configuration is valid.` then a plan ending in:

```text
Plan: 19 to add, 0 to change, 0 to destroy.
```

**Read the plan.** Check that the globally unique names carry your suffix, e.g. `stnakobadev<suffix>`, `kv-nakoba-dev-<suffix>`, `oai-nakoba-dev-<suffix>`.

| What | Terraform resource | Why it exists |
|---|---|---|
| Resource group `rg-nakoba-dev` | `azurerm_resource_group` | One box to own and delete everything |
| VNet + subnet | `modules/networking` | Compute isn't on the public internet by default |
| Storage, Key Vault, App Insights, ACR | `modules/workspace` | The four things an Azure ML workspace depends on |
| ML workspace + `cpu-cluster-dev` (0–1 nodes) | `modules/workspace` | Jobs, registry, compute; scales to zero when idle |
| User-assigned identity + 3 roles | `modules/identity` | The endpoint pulls images and reads storage/secrets without keys |
| Azure OpenAI + 2 deployments | `modules/ai` | Embeddings and chat for RAG. Local (key) auth is **disabled** |
| AI Search (Basic) | `modules/ai` | Hybrid vector + keyword index. Key auth **disabled** |
| 2 role assignments | root `main.tf` | Endpoint identity gets OpenAI User + Search Index Data **Reader** (read-only) |

## 4.3 Apply

```bash
terraform -chdir=terraform apply tfplan
```

This doesn't ask for confirmation because you're applying the plan you just reviewed. Expect **15–30 minutes**; the ML workspace and Search are the slow ones.

✅ **Expected:**

```text
Apply complete! Resources: 19 added, 0 changed, 0 destroyed.

Outputs:
acr_login_server = "acrnakobadev<suffix>.azurecr.io"
...
workspace_name = "mlw-nakoba-dev"
```

> Never run `./tfplan`. It's a binary for `terraform apply`, not a program. Delete it after applying: `rm -f terraform/tfplan`.

## 4.4 Load your lab variables

From now on, start every terminal with this:

```bash
source scripts/lab_env.sh
```

✅ **Expected:** every line filled in, nothing `<missing>`:

```text
Nakoba lab environment
  NAKOBA_SUFFIX               = jd42
  RG                          = rg-nakoba-dev
  WS                          = mlw-nakoba-dev
  ENDPOINT_NAME               = nakoba-escalation-risk-ep-jd42
  ENDPOINT_IDENTITY_ID        = /subscriptions/.../userAssignedIdentities/id-nakoba-endpoint-dev
  NAKOBA_OPENAI_ENDPOINT      = https://oai-nakoba-dev-jd42.openai.azure.com/
  NAKOBA_SEARCH_ENDPOINT      = https://srch-nakoba-dev-jd42.search.windows.net
  NAKOBA_EMBEDDING_DEPLOYMENT = text-embedding-3-large
  NAKOBA_CHAT_DEPLOYMENT      = gpt-5-6-sol
  AZURE_TENANT_ID             = xxxxxxxx-....
```

## 4.5 Verify

```bash
az resource list -g "$RG" --query "[].{name:name, type:type, location:location}" -o table
az ml compute show -n cpu-cluster-dev -g "$RG" -w "$WS" --query "{size:size, min:scale_settings.min_instances, max:scale_settings.max_instances}" -o table
```

**Portal check:**

1. Portal → **Resource groups** → `rg-nakoba-dev`: about 10 resources.
2. Open the **Azure Machine Learning** workspace → **Launch studio** → **Compute** → **Compute clusters** → `cpu-cluster-dev`, *0 nodes* (scaled to zero, not billing).
3. Open the **Azure OpenAI** resource → **Keys and Endpoint**: keys are disabled. That's intentional; everything uses Entra ID.
4. Portal → `rg-tfstate` → storage → **Containers** → `tfstate`: `nakoba-dev.tfstate` now exists.

## ✅ Checkpoint

- [ ] `Apply complete! Resources: 19 added`
- [ ] `source scripts/lab_env.sh` shows no `<missing>`
- [ ] Workspace opens in Azure ML studio; cluster shows 0 nodes
- [ ] `nakoba-dev.tfstate` exists in your state container

Stuck? [Troubleshooting → Step 04](13-troubleshooting.md#step-04-provision).

Next: [05 – Train and register the champion →](05-train-and-register.md)
