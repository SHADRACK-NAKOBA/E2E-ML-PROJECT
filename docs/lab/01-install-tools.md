# Step 01: Install the tools

[← 00 Before you start](00-before-you-start.md) · Next: [02 – Get the code →](02-get-the-code.md)

**Goal:** every tool installed and showing a version. **Time:** 30 minutes.

## 1.1 Install

| Tool | Version used | Windows | macOS | Linux |
|---|---|---|---|---|
| **Git** (+ Git Bash on Windows) | any recent | https://git-scm.com/downloads, defaults | `brew install git` | `sudo apt install git` |
| **Python 3.10** | 3.10.x | https://www.python.org/downloads/release/python-31011/: tick **Add python.exe to PATH** | `brew install python@3.10` | `sudo apt install python3.10 python3.10-venv` (or pyenv) |
| **Azure CLI** | 2.6x+ | https://aka.ms/installazurecliwindows | `brew install azure-cli` | https://learn.microsoft.com/cli/azure/install-azure-cli-linux |
| **Terraform** | ≥ 1.5 | `winget install Hashicorp.Terraform` | `brew tap hashicorp/tap && brew install hashicorp/tap/terraform` | https://developer.hashicorp.com/terraform/install |
| **GitHub CLI** | any recent | `winget install GitHub.cli` | `brew install gh` | https://cli.github.com |
| **VS Code** (recommended) | any | https://code.visualstudio.com | same | same |

> **Why Python 3.10?** The Azure ML training image and CI both use 3.10, and the pinned versions (numpy 1.26, pandas 2.2, mlflow 2.12) don't install on 3.12+. You can have 3.10 alongside newer Pythons.

## 1.2 Open the right terminal

- **Windows:** use **Git Bash** (Start menu → *Git Bash*), not PowerShell or CMD. Every command in this lab is bash.
- **macOS/Linux:** your normal terminal.

## 1.3 Windows Git Bash: two one-time fixes

```bash
# 1) Stop Git Bash rewriting Azure IDs like /subscriptions/... into C:/Program Files/Git/subscriptions/...
#    (this causes misleading "MissingSubscription" errors)
echo 'export MSYS_NO_PATHCONV=1' >> ~/.bashrc

# 2) Only if `az --version` says "command not found" in Git Bash:
echo 'export PATH="$PATH:/c/Program Files/Microsoft SDKs/Azure/CLI2/wbin"' >> ~/.bashrc

source ~/.bashrc
```

## 1.4 Azure ML CLI extension

```bash
az extension add --name ml --yes
az extension show --name ml --query version -o tsv
```

✅ **Expected:** a version like `2.x.x`.

## 1.5 Verify everything

```bash
git --version
python --version      # Windows Git Bash; on macOS/Linux use: python3.10 --version
az --version | head -1
az extension show --name ml --query name -o tsv
terraform version | head -1
gh --version | head -1
```

✅ **Expected (versions can be newer):**

```text
git version 2.4x.x
Python 3.10.x
azure-cli                         2.6x.x
ml
Terraform v1.x.x
gh version 2.x.x
```

> If `python --version` shows 3.11/3.12/3.13 on Windows, use `py -3.10` wherever this lab says `python` when creating the virtual environment (Step 02). After the venv is activated, plain `python` is 3.10.

## 1.6 Sign in

```bash
az login                                     # a browser opens; sign in
az account list -o table                     # find your subscription
az account set --subscription "<subscription-id>"
az account show --query "{name:name, id:id, tenant:tenantId, user:user.name}" -o table

gh auth login                                # GitHub.com → HTTPS → Login with a web browser
gh auth status
```

✅ **Expected:** `az account show` shows the subscription from Step 00, and `gh auth status` says *Logged in to github.com*.

Now go back and do [Step 0.5 (model + quota check)](00-before-you-start.md#05-check-model-availability-and-quota-5-minutes-do-it-now) if you haven't.

## ✅ Checkpoint

- [ ] All six tools print a version
- [ ] `az extension show --name ml` works
- [ ] (Windows) `MSYS_NO_PATHCONV=1` is in `~/.bashrc`
- [ ] `az account show` shows the right subscription
- [ ] `gh auth status` is logged in

Next: [02 – Get the code and prove it locally →](02-get-the-code.md)
