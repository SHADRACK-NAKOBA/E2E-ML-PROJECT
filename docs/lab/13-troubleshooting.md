# Step 13: Troubleshooting

[← Lab index](README.md)

Find your step, then match the **symptom**. "Guide §22.x" points to the full story in [`docs/END_TO_END_IMPLEMENTATION_GUIDE.md`](../END_TO_END_IMPLEMENTATION_GUIDE.md), section 22.

**Three habits that solve most problems:**

1. `echo "$RG $WS $ENDPOINT_NAME"`. Empty variables cause misleading errors (guide §22.16). Fix: `source scripts/lab_env.sh`.
2. Windows: `echo $MSYS_NO_PATHCONV` must print `1` (guide §22.13).
3. RBAC just changed? Wait 5–10 minutes, then `az logout && az login` for a fresh token (guide §22.41, §22.45).

## Step 01–02: Tools and local setup

| Symptom | Cause | Fix |
|---|---|---|
| `az: command not found` in Git Bash | CLI not on Git Bash PATH | Step 1.3, fix 2 |
| `pip install` fails building numpy/pandas | Python 3.11+ instead of 3.10 | `py -3.10 -m venv .venv` (delete the old `.venv` first) |
| `ModuleNotFoundError: pkg_resources` when training locally | venv created without setuptools | `pip install "setuptools<75"` |
| `ModuleNotFoundError: No module named 'agentic'` / `'rag'` | Running from the wrong folder | Run from the repo root; use `python -m rag.xxx` (guide §22.42) |
| `gh repo create` says name already exists | You already have a repo with that name | Use another name, e.g. `nakoba-mlops`, in Steps 2.2 and 7 |

## Step 03: Terraform state

| Symptom | Cause | Fix |
|---|---|---|
| `The storage account named sttfstate... is already taken` | Globally unique name | Add a digit: `TFSTATE_SA=sttfstate<suffix>1` |
| `terraform init`: `Failed to get existing workspaces` / `containers.Client#ListBlobs: 403` | Wrong account/container in backend file, or no access | Check `dev-backend.tfbackend` matches what you created; `terraform init -reconfigure -backend-config=envs/dev-backend.tfbackend` (guide §22.1) |
| Backend file not in your commit | `.gitignore` ignores `*.tfbackend` | Only `dev-backend.tfbackend` is excepted. Keep that exact file name (guide §22.27) |

## Step 04: Provision

| Symptom | Cause | Fix |
|---|---|---|
| `name_suffix must be empty or 3-6 lowercase letters/digits` | Invalid suffix | Fix it in `dev.tfvars` |
| `... is already in use` / `AlreadyExists` / `VaultAlreadyExists` / `StorageAccountAlreadyTaken` | Name not unique (or your own deleted Key Vault within 7 days) | Choose a different `name_suffix` |
| `MissingSubscriptionRegistration` for `Microsoft.MachineLearningServices` (or CognitiveServices, Search…) | Resource provider not registered on a new subscription | `az provider register --namespace Microsoft.MachineLearningServices` (and the one named), wait until `az provider show -n <ns> --query registrationState` = `Registered` |
| Search: `InsufficientResourcesAvailable` / capacity error | No Search capacity in that region | Add `search_location = "westus2"` (or another region) to `dev.tfvars` (guide §22.36) |
| OpenAI deployment: `InsufficientQuota` / `DeploymentModelNotSupported` / model not found | No quota or model not offered | Step 0.5. Set `chat_model_name/version/chat_deployment_name` to an available model, or lower `capacity` in `modules/ai/main.tf` |
| Compute cluster: quota error for `Standard_DS2_v2` | No DSv2 vCPU quota | Request quota (Step 0.5) (guide §22.2, §22.18) |
| `AuthorizationFailed` creating `azurerm_role_assignment` | You're Contributor, not Owner | Ask for **Owner** or **User Access Administrator** on the subscription |
| Plan shows changes to Application Insights or RAI policy on every run | Azure-populated defaults | Already handled in code (`ignore_changes`, `Microsoft.DefaultV2`); review, don't blindly apply (guide §22.3, §22.38) |
| Apply seems stuck on Search or workspace | Long control-plane operations | Wait (up to 20–30 min); check the RG's **Deployments** blade. Don't Ctrl+C (guide §22.39) |
| `bash: ./tfplan: cannot execute binary file` | Ran the plan file | Use `terraform -chdir=terraform apply tfplan` (guide §22.48) |
| `lab_env.sh` shows `<missing>` values | Outputs not available | Run `terraform -chdir=terraform output`. If it's empty, `init` and `apply` didn't finish |

## Step 05: Train and register

| Symptom | Cause | Fix |
|---|---|---|
| Error mentioning API version / `workspace not found` | `$RG`/`$WS` empty | `source scripts/lab_env.sh` (guide §22.16) |
| Job stuck in `Preparing` for 20+ min | First image build | Normal the first time. Check Studio → Jobs → *Outputs + logs* → `azureml-logs/20_image_build_log.txt` |
| Image build fails with ACR auth error | Workspace can't push/pull ACR | `az acr login --name <acr-name>` to test; re-run `terraform apply` |
| Job stuck in `Queued` | Cluster can't scale up (quota) | Studio → Compute → cluster → errors. Request DSv2 quota (guide §22.2) |
| `az ml job stream` throws `Incorrect padding` | Local CLI decoding bug | Ignore it and use the polling loop in 5.3 (guide §22.19) |
| `az ml job download --all` fails | Known issue with this layout | Use `--output-name evaluation_output` (guide §22.17) |
| `az ml model create`: path not found | Job not `Completed`, or wrong `$JOB_NAME` | `echo $JOB_NAME`; check the job's **Outputs** has `model/` |
| `Version 1 already exists` | You registered it already | Fine. Continue (or use `--version 2` and update `deploy/deployment.yml`) |

## Step 06: Deploy endpoint

| Symptom | Cause | Fix |
|---|---|---|
| Endpoint: `identity ... resource_id` invalid / still shows `${{env.ENDPOINT_IDENTITY_ID}}` | Placeholder not replaced | Use the `sed` line in 6.1 and create from `deploy/endpoint.local.yml` (guide §22.7, §22.8) |
| `MissingSubscription` / resource ID becomes `C:/Program Files/Git/subscriptions/...` | Git Bash path conversion | `export MSYS_NO_PATHCONV=1` (guide §22.13) |
| Endpoint name already exists (in another subscription) | Endpoint names are unique per region | `lab_env.sh` adds your suffix. Check `echo $ENDPOINT_NAME` |
| Deployment fails: `ImagePullFailure` / can't pull image | Identity lacks `AcrPull` | Terraform grants it. Re-run `terraform apply`, wait 5 min, recreate the deployment (guide §22.10) |
| Deployment fails: `ResourceNotReady` / liveness probe failed | Container crashed at start | `az ml online-deployment get-logs --name champion --endpoint-name "$ENDPOINT_NAME" -g "$RG" -w "$WS" --lines 200` (guide §22.11, §22.6) |
| Deployment: `OutOfQuota` / `NotEnoughCores` | Endpoint vCPU quota | Request quota, or delete other endpoints (guide §22.9) |
| Invoke: feature/categorical count mismatch | Request doesn't match the training schema | Use `deploy/sample-request.json`; keep all 10 fields (guide §22.12) |
| `--request-file <(echo ...)` fails on Windows (`/dev/fd/63`) | Windows CLI can't read Git Bash pipes | Use a real file (guide §22.33) |
| `curl` with token: 401/403 | Wrong token audience, or no rights on the workspace | Token must be for `https://ml.azure.com`; you need Owner/Contributor/AzureML Data Scientist on the workspace |

## Step 07: CI/CD

| Symptom | Cause | Fix |
|---|---|---|
| `az role assignment create`: `Principal ... does not exist in the directory` | New service principal not replicated yet | Wait 30–60 s and re-run |
| `AADSTS700213` / `AADSTS70021: No matching federated identity record` | Subject mismatch | `az ad app federated-credential list --id $APP_ID --query "[].subject"` must equal `repo:<you>/<repo>:ref:refs/heads/main` **and** `repo:<you>/<repo>:pull_request`, exact case (guide §22.14, §22.28) |
| Login OK, then Terraform `AuthorizationFailed` | Missing role | Step 7.2: all three roles (guide §22.15) |
| `terraform init` in Actions: 403 on the state blob | Missing **Storage Blob Data Contributor** on the state account | Step 7.2, role 3 |
| `terraform-plan` wants to **create** everything | CI is reading a different state | Backend file on the branch must match Step 03; `key = "nakoba-dev.tfstate"` |
| `secret-scan` fails | Gitleaks found something that looks like a secret | Open the log. If it's real, rotate it and remove it from history; never commit keys |
| CD: `ModuleNotFoundError: numpy/pandas` | Workflow-time dependency missing | Already fixed in `cd.yml` (guide §22.30) |
| CD: model version invalid | Version must be a positive integer | Already uses `GITHUB_RUN_ID` (guide §22.32) |
| CD: `nakoba-escalation-risk:1` not found in champion evaluation | Step 05.5 not done (or different name/version) | Register the champion as version 1 (Step 5.5) |
| CD ends **BLOCKED** | Working as designed | Read Step 7.7 / Step 08. Blocked ≠ failed (guide §22.22) |
| Node.js deprecation warnings in Actions | Action runtime notices | Harmless if the step is green (guide §22.29) |

## Step 08: Champion vs challenger

| Symptom | Cause | Fix |
|---|---|---|
| Still BLOCKED after `max_depth: 6` | The change didn't reach `main`, or champion isn't v1 | `git show main:jobs/train-job.yml | grep max_depth`; check `CHAMPION_MODEL_VERSION` in `cd.yml` |
| Numbers differ slightly from the lab | Different hardware/library builds | Fine if the **decision** matches |
| Canary: `NotEnoughCores` | Second instance needs more quota | Skip the optional canary, or raise quota |

## Step 09: RAG

| Symptom | Cause | Fix |
|---|---|---|
| `401`/`403` from OpenAI or Search | Data-plane roles missing or not yet effective | Step 9.2, wait 10 min, `az logout && az login` (guide §22.40, §22.45) |
| `AADSTS70011: invalid scope` | Search and Cognitive Services scopes combined in one token | Each client requests its own token, as the repo code does (guide §22.43) |
| `DeploymentNotFound` from OpenAI | Deployment name differs | `echo $NAKOBA_CHAT_DEPLOYMENT $NAKOBA_EMBEDDING_DEPLOYMENT`; must match Portal → OpenAI → Deployments |
| `Name or service not known` for `oai-nakoba-dev...` | Endpoint variables not set, or pointing at someone else's service | `source scripts/lab_env.sh` and check `NAKOBA_OPENAI_ENDPOINT` / `NAKOBA_SEARCH_ENDPOINT` show **your** suffix |
| Correct document retrieved, but it abstains | Score on the wrong scale | Already fixed (normalised reranker score); don't lower the threshold (guide §22.46) |
| Token expired mid-run | Long session | `az login` and re-run (guide §22.41, §22.44) |

## Step 12: Teardown

| Symptom | Cause | Fix |
|---|---|---|
| `terraform destroy` fails on the workspace or a subnet | ML-plane objects (endpoint) still exist | Delete the endpoint first (12.2 step 1), then destroy again |
| Key Vault can't be purged | Purge protection (by design) | It's released after the 7-day retention period |
| Rebuild fails: names in use | Soft-deleted Key Vault / OpenAI | See 12.3 |
