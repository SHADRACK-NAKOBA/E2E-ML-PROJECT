# Nakoba

**A full-lifecycle MLOps platform on Azure ML, built around a connected-vehicle warranty/service-escalation risk model.**

Nakoba is a personal project, built on my own initiative — not an employer deliverable. I built it to demonstrate, end to end, the same platform-ownership patterns I apply professionally: infrastructure as code, CI/CD-gated model promotion, managed endpoint deployment, drift/monitoring, and rollback — without the scope boundaries of any single employer's backlog. It's built on Azure ML and Azure AI Foundry-adjacent patterns specifically, not ported from another cloud.

## The problem it solves

Predict which incoming warranty/service claims for a connected vehicle or equipment fleet are at high risk of escalating into a costly, disputed, or SLA-breaching repair — early enough in intake that a senior technician gets routed to it, and parts get pre-staged at the dealer before the vehicle arrives.

I picked this domain because it generalizes across any manufacturer with sensor-equipped products and a dealer/service network (automotive, industrial equipment, appliances) — it's not built for or copied from any single company's internals.

## What's actually here vs. what's narrated

This repo prioritizes the platform scaffolding — the part that's usually invisible in a portfolio — over model sophistication. The model itself (XGBoost classifier) is intentionally simple. The infrastructure, promotion gates, identity, and monitoring around it are the point.

## Architecture at a glance

```
Git (source of truth)
  │
  ├─ Terraform ─────────► Azure ML workspace, compute, ACR, Key Vault,
  │                        networking, managed identities  (all declarative)
  │
  ├─ GitHub Actions CI ──► lint, unit tests, Terraform plan, secret scan
  │                        on every PR — nothing merges without green checks
  │
  ├─ GitHub Actions CD ──► on merge to main: apply infra, build+push env
  │                        image, submit training job, register candidate
  │                        model with metrics + lineage metadata
  │
  └─ Promotion gate ─────► candidate compared against production champion
                            on F1, latency, and per-segment fairness before
                            traffic shifts — never an automatic promotion
```

## Directory layout

| Path | What it is | Why it's separate |
|---|---|---|
| `terraform/` | All Azure infra as code (workspace, networking, identity, ACR, Key Vault) | Workspace objects are deployed as versioned code, not clicked into the portal — see `docs/DECISIONS.md` #1 |
| `environments/` | Pinned conda environment for training/serving | Runtime version is a release artifact, not an assumption |
| `src/` | Training code, feature definitions, scoring script | The actual model logic — deliberately the smallest part of the repo |
| `jobs/` | Azure ML job YAMLs (training job, hyperparameter sweep) | Jobs are declarative and reproducible, not run interactively |
| `deploy/` | Managed online endpoint + deployment config | Endpoint/deployment are versioned config, not portal clicks |
| `monitoring/` | Drift checks, the 4-layer monitoring definitions | Uptime ≠ model health — see `docs/DECISIONS.md` #6 |
| `rag/` | Ingestion, hybrid retrieval + rerank, grounding/authorization guardrails, eval harness | The dealer/technician knowledge-assistant half of the JD's GenAI scope — see `docs/DECISIONS_RAG_AGENTIC.md` |
| `agentic/` | Structured tool schemas, an MCP server, classified-failure retry logic, tenant-scoped semantic cache keys | The agentic/MCP half of the JD's GenAI scope |
| `.github/workflows/` | CI (every PR, including a RAG eval gate) and CD (on merge to main) pipelines | Build once, promote the same artifact through every stage |
| `docs/DECISIONS.md`, `docs/DECISIONS_RAG_AGENTIC.md` | Every non-obvious design decision, and what I rejected | The "why," not just the "what" |
| `docs/COPILOT_STUDIO_AND_TOOLING_NOTES.md` | Honest scoping of the two JD items that aren't buildable as generic code | Padding the repo with fake coverage is worse than naming the real gap |
| `scripts/rollback.sh`, `scripts/promote_challenger.py` | One-command traffic rollback; champion-vs-challenger promotion gate | Rollback has to be a config change, not an incident-time investigation |
| `docs/lab/`, `scripts/lab_env.sh` | Step-by-step lab to rebuild the whole platform in your own subscription; helper that exports your environment from Terraform outputs | A platform someone else can reproduce from the repo alone is the real test of "infrastructure as code" |

## The GenAI / agentic layer, concretely

- **RAG** (`rag/`): hybrid (vector + keyword) retrieval against Azure AI Search, metadata-filtered *before* anything reaches the model, reranked, groundedness-checked with abstention, and evaluated in CI against a known eval set (`rag/eval_data/`).
- **Agentic/MCP** (`agentic/`): claim-status and claim-escalation tools exposed over the Model Context Protocol, with pydantic-validated I/O, classified failure handling (transient/malformed/persistent/auth/rate-limit each handled differently), and a tenant-scoped semantic cache key design.
- **The one rule that ties both together:** the model is never the authorization boundary. `rag/guardrails.py::ActionAuthorizationGuard` checks the real caller's real role against a server-side permission table on every tool call — a prompt-injected instruction in a retrieved document or a user message can't grant itself privileges. See `tests/test_guardrails.py` for the concrete test of that claim.


## Build it yourself

**[Step-by-step lab → `docs/lab/`](docs/lab/README.md)** takes you from an empty Azure subscription to this whole platform running in your own account: Terraform, training, the endpoint, CI/CD over OIDC, champion/challenger, RAG, MCP and drift. Every step has exact commands, expected output and fixes for known errors. Set your own `name_suffix` (lab Step 00) so your globally unique Azure names don't collide with anyone else's.

The short version, once Steps 00–03 (tools, state storage, your `dev.tfvars`) are done:

```bash
# 1. Infrastructure (remote state)
terraform -chdir=terraform init -backend-config=envs/dev-backend.tfbackend
terraform -chdir=terraform apply -var-file=envs/dev.tfvars
source scripts/lab_env.sh            # exports RG, WS, ENDPOINT_NAME, endpoints...

# 2. Environment, data, training job
az ml environment create -f environments/train-env.yml -g "$RG" -w "$WS"
python src/generate_synthetic_data.py --rows 20000 --out data/synthetic_claims.csv
az ml data create --name nakoba-synthetic-claims --version 1 --path data/synthetic_claims.csv --type uri_file -g "$RG" -w "$WS"
JOB_NAME=$(az ml job create -f jobs/train-job.yml -g "$RG" -w "$WS" --query name -o tsv)

# 3. Register the champion from the exact job artifact (after the job completes)
az ml model create --name nakoba-escalation-risk --version 1 --type mlflow_model \
  --path "azureml://jobs/${JOB_NAME}/outputs/artifacts/paths/model/" -g "$RG" -w "$WS"

# 4. Entra-protected managed endpoint
sed "s|\${{env.ENDPOINT_IDENTITY_ID}}|${ENDPOINT_IDENTITY_ID}|" deploy/endpoint.yml > deploy/endpoint.local.yml
az ml online-endpoint create -f deploy/endpoint.local.yml --name "$ENDPOINT_NAME" -g "$RG" -w "$WS"
az ml online-deployment create -f deploy/deployment.yml --endpoint-name "$ENDPOINT_NAME" --all-traffic -g "$RG" -w "$WS"
az ml online-endpoint invoke --name "$ENDPOINT_NAME" --request-file deploy/sample-request.json -g "$RG" -w "$WS"
```

Why each choice was made, and what was rejected, is in `docs/DECISIONS.md`. The full build history, including every error hit and its fix, is in `docs/END_TO_END_IMPLEMENTATION_GUIDE.md`.

## Status

Actively built as a portfolio reference implementation. Not connected to any real telemetry feed — `data/` uses a synthetic warranty-claims generator (`src/generate_synthetic_data.py`) so the repo is runnable without any proprietary or real customer data.
