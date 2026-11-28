# Step 07: CI/CD with GitHub Actions and OIDC

[← 06 Deploy the endpoint](06-deploy-endpoint.md) · Next: [08 – Champion vs challenger →](08-champion-challenger.md)

**Goal:** every pull request is checked (lint, tests, RAG eval gate, Terraform plan, secret scan), and every merge to `main` re-applies infrastructure, trains a **challenger** and runs the **promotion gate**, with GitHub signing in to Azure by **OIDC** (no client secret anywhere). **Time:** 60 minutes.

```bash
cd ~/projects/E2E-ML-PROJECT && source scripts/lab_env.sh
export GH_REPO="$(gh api user --jq .login)/E2E-ML-PROJECT"
export SUB_ID=$(az account show --query id -o tsv)
export TENANT_ID=$(az account show --query tenantId -o tsv)
export TFSTATE_SA=$(sed -nE 's/^storage_account_name *= *"(.*)"/\1/p' terraform/envs/dev-backend.tfbackend)
echo "$GH_REPO | $SUB_ID | $TFSTATE_SA"
```

## 7.1 Create the identity GitHub will use

```bash
APP_ID=$(az ad app create --display-name "nakoba-github-actions-${NAKOBA_SUFFIX}" --query appId -o tsv)
az ad sp create --id "$APP_ID" --query id -o tsv
echo "APP_ID=$APP_ID"
```

## 7.2 Give it exactly the roles the pipelines need

Authentication (OIDC) and authorization (roles) are separate. Logging in works without these, but Terraform then fails.

```bash
# 1) Create and update resources (Terraform, az ml jobs/models)
az role assignment create --assignee "$APP_ID" --role "Contributor" \
  --scope "/subscriptions/$SUB_ID"

# 2) Terraform manages role assignments inside the resource group
az role assignment create --assignee "$APP_ID" --role "User Access Administrator" \
  --scope "/subscriptions/$SUB_ID/resourceGroups/$RG"

# 3) Read/write Terraform state with Entra ID (the workflows set ARM_USE_AZUREAD=true)
az role assignment create --assignee "$APP_ID" --role "Storage Blob Data Contributor" \
  --scope "$(az storage account show -n "$TFSTATE_SA" -g rg-tfstate --query id -o tsv)"
```

✅ **Expected:** three JSON role assignments.

> **Why subscription-level Contributor?** Terraform manages the resource group itself and registers resource providers. In a real company you'd use a narrower custom role. For a personal lab subscription this is the pragmatic choice.

## 7.3 Trust your repo: federated credentials

The subject must match **exactly** what GitHub sends. Pull requests and `main` send **different** subjects, so you need both:

```bash
cat > fic-main.json <<EOF2
{ "name": "github-main", "issuer": "https://token.actions.githubusercontent.com",
  "subject": "repo:${GH_REPO}:ref:refs/heads/main", "audiences": ["api://AzureADTokenExchange"] }
EOF2
cat > fic-pr.json <<EOF2
{ "name": "github-pull-request", "issuer": "https://token.actions.githubusercontent.com",
  "subject": "repo:${GH_REPO}:pull_request", "audiences": ["api://AzureADTokenExchange"] }
EOF2

az ad app federated-credential create --id "$APP_ID" --parameters @fic-main.json
az ad app federated-credential create --id "$APP_ID" --parameters @fic-pr.json
az ad app federated-credential list --id "$APP_ID" --query "[].subject" -o tsv
rm -f fic-main.json fic-pr.json
```

✅ **Expected:**

```text
repo:<you>/E2E-ML-PROJECT:ref:refs/heads/main
repo:<you>/E2E-ML-PROJECT:pull_request
```

> The subject is case-sensitive and must use your **exact** GitHub username and repo name.

## 7.4 Add the three repo secrets

These are IDs, not passwords. There is **no** client secret in this design.

```bash
gh secret set AZURE_CLIENT_ID       --repo "$GH_REPO" --body "$APP_ID"
gh secret set AZURE_TENANT_ID       --repo "$GH_REPO" --body "$TENANT_ID"
gh secret set AZURE_SUBSCRIPTION_ID --repo "$GH_REPO" --body "$SUB_ID"
gh secret list --repo "$GH_REPO"
```

(Portal way: repo → **Settings** → **Secrets and variables** → **Actions** → **New repository secret**.)

Make sure Actions are enabled: repo → **Actions** tab → if asked, **I understand my workflows, go ahead and enable them**.

## 7.5 Open your first pull request

Your settings branch from Step 03 is ready:

```bash
git checkout setup/my-environment
gh pr create --base main --title "Configure my environment" \
  --body "State backend, name suffix and code owners for my deployment."
gh pr checks --watch
```

✅ **Expected:** four green checks in 3–6 minutes:

| Check | What it proves |
|---|---|
| `lint-and-test` | Ruff + 42 unit tests pass |
| `rag-eval-gate` | The RAG evaluation suite runs on every PR: prompt/retrieval changes are production changes |
| `terraform-plan` | OIDC login works, state is readable, and the plan matches reality |
| `secret-scan` | Gitleaks found no credentials in the history |

Open the `terraform-plan` log (PR → **Checks** → **terraform-plan** → *Terraform plan*). Because you already applied from your laptop with the same state, it should say:

```text
No changes. Your infrastructure matches the configuration.
```

That's remote state doing its job. If it shows a few small in-place updates instead (Azure sometimes fills in defaults), read them; anything that says **destroy** or **replace** means your backend or tfvars don't match what you applied in Step 04.

## 7.6 Protect `main`

Repo → **Settings** → **Branches** → **Add branch ruleset** (or *Add classic branch protection rule*):

- Branch: `main`
- ✅ **Require a pull request before merging**
- ✅ **Require status checks to pass** → add `lint-and-test`, `rag-eval-gate`, `terraform-plan`, `secret-scan`
- ✅ **Block force pushes**

From now on nothing reaches `main` without green checks.

## 7.7 Merge and watch CD

```bash
gh pr merge --squash --delete-branch
git checkout main && git pull
gh run watch --exit-status "$(gh run list --workflow CD --limit 1 --json databaseId --jq '.[0].databaseId')"
```

(Or: repo → **Actions** → **CD** → the running workflow.)

CD runs three jobs, **30–45 minutes** total:

1. **apply-infra:** `terraform plan -out=tfplan` then `apply tfplan` (applies exactly the reviewed plan). Expect *No changes*.
2. **train-and-register:** registers the environment, generates data, registers it as `nakoba-synthetic-claims:<12-char git sha>`, trains, and registers `nakoba-escalation-risk-challenger:<run id>`.
3. **evaluate-models:** evaluates champion **v1** and the new challenger with the **same evaluator on the same data**, then runs `scripts/promote_challenger.py`.

✅ **Expected end of the log:**

```text
Champion F1: 0.4715...
Challenger F1: 0.4715...
...
PROMOTION BLOCKED:
  - Challenger F1 (0.4715) does not beat champion (0.4715).
Promotion gate result: BLOCKED
The challenger remains unpromoted. Existing champion remains active.
```

and the workflow is **green**.

**That's correct.** The challenger is the same code on the same seeded data, so it ties. The pipeline doesn't promote a model that isn't *better*, and a governance "no" is not a pipeline failure (exit code `2` = blocked, other non-zero = technical failure). Step 08 makes it say yes.

**Studio check:** **Models** now has `nakoba-escalation-risk-challenger` with tags `git_sha`, `source_job` and `github_actor`. Every model traces back to a commit and a person.

## ✅ Checkpoint

- [ ] App registration + 3 role assignments + 2 federated credentials
- [ ] 3 repo secrets set; no client secret exists
- [ ] PR showed 4 green checks; Terraform plan said *No changes*
- [ ] `main` is protected
- [ ] CD finished green with **Promotion gate result: BLOCKED**

Stuck? [Troubleshooting → Step 07](13-troubleshooting.md#step-07-cicd).

Next: [08 – Champion vs challenger →](08-champion-challenger.md)
