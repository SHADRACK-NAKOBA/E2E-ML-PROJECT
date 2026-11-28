# Build Nakoba yourself: step-by-step lab

This lab takes you from an empty Azure subscription to the **full Nakoba platform running in your own account**:

- infrastructure as code (Terraform)
- an XGBoost model trained, registered and served on Azure ML
- CI/CD with GitHub Actions over OIDC (no secrets)
- a champion/challenger promotion gate
- a grounded RAG assistant on Azure OpenAI + Azure AI Search
- MCP tools that call it all with server-side authorization

You follow the same path the platform was built on, with every command written out, the output you should see, and the fixes for every error that came up along the way.

## How to use this lab

- Do the steps **in order**. Each one ends with a ✅ **Checkpoint**. Don't move on until every box is ticked.
- Commands are written for **bash**. On Windows, use **Git Bash** (installed with Git). Lines starting with `#` are comments.
- Anything in `<angle-brackets>` is a value you replace with your own.
- At the start of **every new terminal**, from the repo folder, run `source scripts/lab_env.sh` (from Step 04 onwards). It sets all the variables the commands use.
- If something fails, look up the step in [13 – Troubleshooting](13-troubleshooting.md) first.

## Steps

| # | Step | You'll have | Time | Azure cost while running |
|---|---|---|---|---|
| 00 | [Before you start](00-before-you-start.md) | Accounts, quota, region and name suffix decided | 20 min | – |
| 01 | [Install the tools](01-install-tools.md) | Git, Python 3.10, Azure CLI + ML extension, Terraform, GitHub CLI | 30 min | – |
| 02 | [Get the code and prove it locally](02-get-the-code.md) | Your own GitHub repo, 42 passing tests, a model trained on your laptop | 30 min | – |
| 03 | [Terraform remote state](03-terraform-state.md) | A state storage account and your settings committed | 15 min | pennies |
| 04 | [Provision the infrastructure](04-provision-infrastructure.md) | Azure ML workspace, ACR, Key Vault, OpenAI, AI Search, identity: all from code | 30–45 min | AI Search starts billing |
| 05 | [Train and register the champion](05-train-and-register.md) | Training job on Azure ML, model `nakoba-escalation-risk:1` | 45 min | compute while training |
| 06 | [Deploy the managed online endpoint](06-deploy-endpoint.md) | A live, Entra-protected prediction API | 30 min | endpoint starts billing |
| 07 | [CI/CD with GitHub Actions (OIDC)](07-cicd-github-actions.md) | PR checks + CD pipeline that trains and evaluates on every merge | 60 min | compute while CD runs |
| 08 | [Champion vs challenger](08-champion-challenger.md) | See the gate BLOCK, APPROVE and BLOCK on fairness; canary + rollback | 60 min | compute while CD runs |
| 09 | [RAG on Azure OpenAI + AI Search](09-rag.md) | A grounded, cited, permission-filtered answer from your index | 30 min | tokens (cents) |
| 10 | [MCP agent tools](10-mcp-agent-tools.md) | Agent tools calling your live model and your RAG, with authorization | 20 min | tokens (cents) |
| 11 | [Monitoring and drift](11-monitoring-and-drift.md) | Drift alerts firing on a simulated fleet change | 15 min | – |
| 12 | [Tear down](12-teardown.md) | Nothing left running | 20 min | stops all billing |
| 13 | [Troubleshooting](13-troubleshooting.md) | Every known error, by step | – | – |
| 14 | [Interview prep and sharing](14-interview-prep.md) | Your 60-second pitch, Q&A and a LinkedIn post | – | – |

**Total:** about 7–9 hours. Do Steps 00–06 in one session and 07–12 in a second, ideally the next day, and **tear down at the end**. See the cost notes in Step 00.

## Architecture you're building

```mermaid
flowchart LR
  subgraph GH[GitHub: your repo]
    PR[Pull request] --> CI[CI: ruff, 42 tests,<br/>RAG eval, terraform plan,<br/>gitleaks]
    M[Merge to main] --> CD[CD: terraform apply → data → train →<br/>register → evaluate → promotion gate]
  end
  CD -- OIDC, no secrets --> AZ
  subgraph AZ[Azure: rg-nakoba-dev]
    TF[Terraform-managed:<br/>VNet, Storage, Key Vault, ACR,<br/>App Insights, ML workspace,<br/>compute, identity, OpenAI, Search]
    WS[Azure ML: env, data, jobs,<br/>model registry]
    EP[Managed online endpoint<br/>champion / challenger]
    OAI[Azure OpenAI<br/>embeddings + chat]
    SRCH[(AI Search<br/>hybrid index)]
  end
  MCP[MCP server<br/>agentic/] -->|Entra token| EP
  MCP -->|role → sensitivity filter| SRCH
  MCP --> OAI
```

## Where the deeper explanations live

| Want to know… | Read |
|---|---|
| Why each design decision was made, and what was rejected | [`docs/DECISIONS.md`](../DECISIONS.md), [`docs/DECISIONS_RAG_AGENTIC.md`](../DECISIONS_RAG_AGENTIC.md) |
| The full build story, including all 49 errors hit along the way | [`docs/END_TO_END_IMPLEMENTATION_GUIDE.md`](../END_TO_END_IMPLEMENTATION_GUIDE.md) |
| What the four monitoring layers are | [`monitoring/layers.md`](../../monitoring/layers.md) |
