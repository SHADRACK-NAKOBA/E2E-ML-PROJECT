# Step 03: Terraform remote state and your settings

[← 02 Get the code](02-get-the-code.md) · Next: [04 – Provision the infrastructure →](04-provision-infrastructure.md)

**Goal:** a storage account that holds Terraform's state (so your laptop and GitHub Actions share one source of truth), and your suffix and settings committed. **Time:** 15 minutes.

> **Why remote state?** Terraform remembers what it created in a *state file*. If that file lives on your laptop, the CD pipeline can't see it and would try to create everything again. A blob container both can reach fixes that.

## 3.1 Set your suffix for this terminal

```bash
cd ~/projects/E2E-ML-PROJECT
export SUFFIX="<your-suffix>"        # e.g. jd42 (3-6 lowercase letters/digits)
export TFSTATE_SA="sttfstate${SUFFIX}"
echo "$TFSTATE_SA"
```

## 3.2 Create the state storage

```bash
az group create --name rg-tfstate --location eastus2

az storage account create \
  --name "$TFSTATE_SA" \
  --resource-group rg-tfstate \
  --location eastus2 \
  --sku Standard_LRS \
  --min-tls-version TLS1_2 \
  --allow-blob-public-access false

az storage container create \
  --name tfstate \
  --account-name "$TFSTATE_SA" \
  --auth-mode key
```

✅ **Expected:** the last command prints `{ "created": true }`.

> **`The storage account named ... is already taken`?** Someone else has that name. Add a digit to your suffix *only for this account* (e.g. `export TFSTATE_SA=sttfstatejd421`) and continue.

## 3.3 Point Terraform at it

Replace the contents of `terraform/envs/dev-backend.tfbackend`:

```bash
cat > terraform/envs/dev-backend.tfbackend <<EOF2
# Terraform remote state for the dev environment (non-secret).
resource_group_name  = "rg-tfstate"
storage_account_name = "${TFSTATE_SA}"
container_name       = "tfstate"
key                  = "nakoba-dev.tfstate"
EOF2
cat terraform/envs/dev-backend.tfbackend
```

## 3.4 Add your suffix (and any model changes) to the variables

```bash
cat >> terraform/envs/dev.tfvars <<EOF2

# Makes globally unique Azure names unique to you (see docs/lab/00-before-you-start.md)
name_suffix = "${SUFFIX}"
EOF2
cat terraform/envs/dev.tfvars
```

✅ **Expected:**

```hcl
environment = "dev"
location    = "eastus2"

embedding_model_version = "1"
chat_model_version      = "2026-07-09"

# Makes globally unique Azure names unique to you (see docs/lab/00-before-you-start.md)
name_suffix = "jd42"
```

**Only if Step 0.5 showed `gpt-5.6-sol` isn't available**, also add (with your values):

```hcl
chat_model_name      = "<model>"
chat_model_version   = "<version>"
chat_deployment_name = "<deployment-name>"
```

## 3.5 Commit your settings

These files are **not secret**: names, regions and versions only. CI and CD need them.

```bash
git checkout -b setup/my-environment
git add terraform/envs/dev-backend.tfbackend terraform/envs/dev.tfvars CODEOWNERS
git commit -m "Configure my environment: state backend, name suffix, code owners"
git push -u origin setup/my-environment
```

Don't open a pull request yet; CI needs the Azure sign-in from Step 07. The branch is ready for then.

## ✅ Checkpoint

- [ ] `rg-tfstate` with storage account `sttfstate<suffix>` and container `tfstate`
- [ ] `dev-backend.tfbackend` points to **your** storage account
- [ ] `dev.tfvars` has `name_suffix = "<suffix>"`
- [ ] Branch `setup/my-environment` pushed

Next: [04 – Provision the infrastructure →](04-provision-infrastructure.md)
