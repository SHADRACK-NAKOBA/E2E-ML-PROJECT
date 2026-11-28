# Step 14: Interview prep and sharing your work

[← Lab index](README.md)

## Your 60-second pitch

> "I built an end-to-end MLOps and agentic AI platform on Azure. All infrastructure (ML workspace, networking, identity, Azure OpenAI and AI Search) is Terraform with remote state, and GitHub Actions signs in to Azure through OIDC, so there are no stored secrets. An XGBoost model predicts which warranty claims will escalate. It's trained as an Azure ML job with full lineage, registered, and served on an Entra-protected managed endpoint. Every merge trains a challenger and runs a promotion gate on F1, p95 latency and per-segment fairness, so a model that's better on average but worse for one dealer region is blocked. On top I built a grounded RAG assistant with hybrid search, permission filtering inside the query, normalised reranking and abstention, plus MCP tools that call the model and the RAG with authorization enforced server-side. I also wrote drift monitoring and a one-command rollback."

The longer walkthrough and the security and governance stories are in the [implementation guide, section 26](../END_TO_END_IMPLEMENTATION_GUIDE.md).

## Questions you should be able to answer from this lab

| Question | Where you proved it |
|---|---|
| Why Terraform and remote state instead of portal clicks? | Steps 03–04, 7.5 (*No changes* in CI) |
| How does GitHub authenticate to Azure without a secret? What's in the token subject? | Step 7.3 |
| Why register data and models with versions? What is lineage? | Steps 5.2, 5.5 |
| Why `aad_token` endpoints instead of keys? How did you prove it? | Step 6.4 (HTTP 401) |
| Your pipeline reported BLOCKED. Is that a failure? | Steps 7.7, 08 (exit code 2 vs other) |
| A model has higher F1 but you rejected it. Why? | Step 8.2 (LATAM −0.036) |
| How do you roll back a bad model in production? | Step 8.3 (`rollback.sh`: traffic change, not rebuild) |
| How do you stop RAG from hallucinating? | Step 9.6 (grounding threshold, abstention) |
| How do you stop RAG from leaking internal documents? | Step 9.6 (sensitivity filter **in the Search query**) |
| What was your hardest bug? | RRF 0.03 vs 0.35 threshold (Step 9 key lesson) |
| How do you stop an agent doing something it shouldn't? | Step 10 (server-side role check; the model never grants permissions) |
| Your endpoint is 99.99% up. Is the model healthy? | Step 11 (four layers, PSI, prediction drift) |
| How do you control cost? | Steps 00, 12 (scale-to-zero cluster, delete endpoint, teardown, budget alert) |

## Screenshots worth keeping

1. GitHub PR with the four green checks.
2. CD log showing **BLOCKED**, then **APPROVED**.
3. Azure ML studio: model version with its lineage tags (`git_sha`, `source_job`).
4. Endpoint **Test** tab returning a prediction, plus the curl HTTP 401 without a token.
5. RAG answer with sources, and an abstention.
6. `simulate_drift` output with two alerts.

> Before posting, make sure no screenshot shows subscription IDs, tenant IDs, tokens or emails.

## LinkedIn post template

```text
I just built an end-to-end MLOps + agentic AI platform on Azure, from an empty subscription to production patterns 🚀

🧱 Infrastructure as code: Terraform with remote state; GitHub Actions → Azure via OIDC (zero stored secrets)
🤖 ML: XGBoost escalation-risk model trained as an Azure ML job, versioned data + model lineage, Entra-protected managed endpoint
🛡️ Governance: every merge trains a challenger; the promotion gate checks F1, p95 latency AND per-region fairness.
   My favourite moment: a model with HIGHER F1 got BLOCKED because one region dropped 3.6 points.
🔎 RAG: hybrid search on Azure AI Search, permission filtering inside the query, normalised reranking, abstains when unsure
🔌 MCP tools: an agent can call the live model and the knowledge base, with authorization enforced server-side
📉 Monitoring: PSI-based drift alerts + one-command rollback

Biggest lesson: a governance "no" isn't a pipeline failure, and uptime isn't model health.

Repo: <link to your repo>
#MLOps #Azure #AzureML #Terraform #GitHubActions #RAG #MCP #GenAI
```
