# Step 00: Before you start

[← Lab index](README.md) · Next: [01 – Install the tools →](01-install-tools.md)

**Goal:** make the decisions that, if skipped, cause failures hours later: account permissions, quota, model availability, region and your **name suffix**.

## 0.1 What you need

| Need | Why | How to check |
|---|---|---|
| **GitHub account** | Your copy of the repo, Actions, secrets | You can sign in at github.com |
| **Azure subscription, Pay-As-You-Go** (not the free trial) | Free-trial subscriptions often have no quota for Azure OpenAI models or managed endpoints | Portal → **Subscriptions** → *Offer* is Pay-As-You-Go / Enterprise / MSDN |
| **Owner** on that subscription | Terraform creates **role assignments**, which needs Owner (or Contributor + User Access Administrator) | Portal → **Subscriptions** → your sub → **Access control (IAM)** → **View my access** |
| **Permission to create app registrations** in Microsoft Entra ID | GitHub Actions signs in through an app registration (Step 07) | Entra ID → **App registrations** → **+ New registration** is not greyed out |

> If you use a company subscription, ask your admin for the above *before* starting.

## 0.2 Cost: read this

You pay only while things exist. Two resources bill **by the hour** whether you use them or not:

| Resource | Billing | Rough cost |
|---|---|---|
| Azure AI Search **Basic** | per hour from Step 04 | about US $2.50 per day |
| Managed online endpoint, `Standard_DS2_v2` × 1 | per hour from Step 06 | a few US dollars per day |
| Container Registry Standard, Key Vault, Storage, App Insights | small daily/usage | cents per day |
| Training cluster | scales to 0 after 15 min idle | cents per job |
| Azure OpenAI | per token | cents for this lab |

Check current prices for your region in the [Azure pricing calculator](https://azure.microsoft.com/pricing/calculator/). The plan that keeps costs to a few dollars:

1. Do Steps 04–06 and 07–12 on two consecutive days.
2. If you stop overnight, delete the endpoint (Step 12.1) and recreate it next day (Step 06 takes about 15 minutes).
3. **Always finish with [Step 12 – Tear down](12-teardown.md).**
4. Set a budget alert: Portal → **Cost Management** → **Budgets** → **+ Add** → amount `20` (USD) → alert at 50%, 80%, 100% to your email.

## 0.3 Pick your name suffix

Some Azure names must be **unique across all of Azure**: storage accounts, Key Vaults, container registries, the OpenAI subdomain and the Search service. Online endpoint names must be unique **within a region**. If you used the base names, you'd collide with the original deployment.

Pick a suffix of **3–6 lowercase letters/digits**, e.g. your initials plus two digits: `jd42`.

| Resource | Name with suffix `jd42` |
|---|---|
| Storage | `stnakobadevjd42` |
| Key Vault | `kv-nakoba-dev-jd42` |
| Container registry | `acrnakobadevjd42` |
| Azure OpenAI | `oai-nakoba-dev-jd42` |
| AI Search | `srch-nakoba-dev-jd42` |
| Terraform state storage | `sttfstatejd42` |
| Online endpoint | `nakoba-escalation-risk-ep-jd42` |
| Resource group, ML workspace (not global, unchanged) | `rg-nakoba-dev`, `mlw-nakoba-dev` |

Write it down: **my suffix = `______`**

## 0.4 Pick your region

Default: **East US 2** (`eastus2`) for everything, with AI Search in **East US** (`eastus`). Search capacity in East US 2 has been unavailable at times, which is why it has its own `search_location` variable. Keep these defaults unless Step 0.5 shows a problem.

## 0.5 Check model availability and quota (5 minutes, do it now)

After you install the Azure CLI in Step 01, come back and run these. You can also check in the portal.

```bash
az login
az account set --subscription "<your-subscription-id>"

# 1) Is the chat model offered in eastus2? (the repo uses gpt-5.6-sol, version 2026-07-09)
az cognitiveservices model list --location eastus2 \
  --query "[?model.name=='gpt-5.6-sol'].{model:model.name, version:model.version}" -o table

# 2) Is the embedding model offered?
az cognitiveservices model list --location eastus2 \
  --query "[?model.name=='text-embedding-3-large'].{model:model.name, version:model.version}" -o table
```

✅ **Expected:** at least one row for each model.

**If `gpt-5.6-sol` isn't listed** (models change, and access varies by subscription): pick a chat model that *is* listed, e.g.

```bash
az cognitiveservices model list --location eastus2 \
  --query "[?starts_with(model.name,'gpt-')].{model:model.name, version:model.version}" -o table
```

then in Step 03 you'll add these three lines to `terraform/envs/dev.tfvars`:

```hcl
chat_model_name      = "<model name from the list>"
chat_model_version   = "<its version>"
chat_deployment_name = "<same as the model name, dots replaced by dashes>"
```

**Azure ML VM quota:** Azure ML studio → (after Step 04) **Quota**, or Portal → **Subscriptions** → **Usage + quotas** → filter **Machine Learning**, region East US 2 → **Standard DSv2 Family Cluster Dedicated vCPUs**. You need **at least 4**; 8 if you want the optional canary in Step 08. Request an increase there if it's 0.

## ✅ Checkpoint

- [ ] Pay-As-You-Go (or equivalent) subscription, and you are **Owner**
- [ ] You can create app registrations in Entra ID
- [ ] Budget alert created
- [ ] Suffix chosen: `______`
- [ ] Chat and embedding models available in your region (or replacements noted)
- [ ] DSv2 quota ≥ 4 vCPUs

Next: [01 – Install the tools →](01-install-tools.md)
