# Step 09: Grounded RAG on Azure OpenAI and Azure AI Search

[← 08 Champion vs challenger](08-champion-challenger.md) · Next: [10 – MCP agent tools →](10-mcp-agent-tools.md)

**Goal:** a dealer-support assistant that answers **only from retrieved documents**, cites them, **abstains** when evidence is weak, and never retrieves documents the caller isn't allowed to see. **Time:** 30 minutes. **Cost:** cents of tokens.

```bash
cd ~/projects/E2E-ML-PROJECT && source .venv/Scripts/activate 2>/dev/null || source .venv/bin/activate
source scripts/lab_env.sh
```

## 9.1 How the pipeline works

```text
question
  → embed (text-embedding-3-large, 3072 dims)
  → Azure AI Search HYBRID query (BM25 keywords + vectors), FILTERED by sensitivity
  → GPT re-ranks candidates → normalised relevance 0..1
  → grounding check (top relevance ≥ threshold?)  ── no → ABSTAIN
  → GPT answers from the evidence only → answer + source IDs
```

The knowledge base is `rag/knowledge_base/documents.json`: 4 synthetic documents, 2 `dealer_visible` and 2 `internal`. The numbers in it are demo data, not real manufacturer specs.

## 9.2 Give yourself data-plane access

Terraform disabled API keys on OpenAI and Search, so your own sign-in needs roles to **call** them. Owner on the subscription manages the resources but can't read the data. That's the control-plane vs data-plane split.

```bash
ME=$(az ad signed-in-user show --query id -o tsv)
OAI_ID=$(az cognitiveservices account list -g "$RG" --query "[0].id" -o tsv)
SRCH_ID=$(az search service list -g "$RG" --query "[0].id" -o tsv)

az role assignment create --assignee-object-id "$ME" --assignee-principal-type User \
  --role "Cognitive Services OpenAI User" --scope "$OAI_ID"
az role assignment create --assignee-object-id "$ME" --assignee-principal-type User \
  --role "Search Service Contributor" --scope "$SRCH_ID"        # create the index
az role assignment create --assignee-object-id "$ME" --assignee-principal-type User \
  --role "Search Index Data Contributor" --scope "$SRCH_ID"     # upload and query documents
```

⏳ **Wait 5–10 minutes** for the roles to take effect. Then refresh your token: `az logout && az login`, re-select the subscription, and run `source scripts/lab_env.sh` again.

> The **endpoint's** identity only got *Search Index Data **Reader*** and *OpenAI User* (Terraform, Step 04): runtime is read-only. Writing to the index is a human/ingestion permission, kept separate on purpose.

## 9.3 Create the index

```bash
python -m rag.create_index
```

✅ **Expected:** a message that index `nakoba-rag-dev` was created or updated. Fields: `id, source_doc_id, text, source, document_owner, sensitivity, chunk_index, content_vector (3072)`.

> Always run these as `python -m rag.xxx` **from the repo root**; `python rag/xxx.py` breaks the package imports.

## 9.4 Ingest the documents

```bash
python -m rag.ingest_live
```

✅ **Expected:** 4 chunks embedded and uploaded, ending with `Search index: nakoba-rag-dev`.

**Portal check:** your AI Search service → **Indexes** → `nakoba-rag-dev`: **Document count 4**. Open **Search explorer** → *Search* to see the documents and their `sensitivity`.

## 9.5 Ask a question

```bash
python -m rag.run_live
```

✅ **Expected:**

```text
Question: What's the torque spec for the rear axle nut on a Touring model?

LIVE RAG RESULT
============================================================
Abstained: False
Grounding score: 1.0
Grounding: Sufficient grounding evidence found.
Sources: ['repair_manual_touring_rear_axle', ...]

Answer:
The rear axle nut torque is 95 ft-lb (129 Nm).
```

## 9.6 Prove the guardrails

```bash
python - <<'EOF2'
from rag.run_live import ask_dealer_knowledge

def show(title, r):
    print(f"\n== {title}\nabstained={r.abstained} sources={r.sources}\n{r.answer}")

# 1) Off-topic question: should ABSTAIN instead of guessing
show("off-topic", ask_dealer_knowledge("What is the capital of France?", allowed_sensitivity=["dealer_visible"]))

# 2) Internal warranty policy, asked as a dealer: internal docs are never retrieved
show("dealer asks internal policy", ask_dealer_knowledge(
    "What is the approval workflow for a CPO powertrain warranty claim?", allowed_sensitivity=["dealer_visible"]))

# 3) Same question as a warranty reviewer: internal docs are in scope
show("reviewer asks internal policy", ask_dealer_knowledge(
    "What is the approval workflow for a CPO powertrain warranty claim?", allowed_sensitivity=["dealer_visible", "internal"]))
EOF2
```

✅ **Expected:**

1. **Off-topic:** `abstained=True`, no sources.
2. **Dealer asking an internal question:** abstains or answers without any `warranty_policy_*` source. The internal documents were **filtered out inside the Search query**, before the model saw anything.
3. **Reviewer:** sources include `warranty_policy_approval_workflow` / `warranty_policy_cpo_powertrain`.

> **Key lesson (from the original build):** the correct document was first in the results, but the system still abstained because Azure's hybrid **RRF score (~0.03)** was compared with a **0.35** relevance threshold. Different scales. The fix kept the RRF score for ranking and added a **normalised 0–1 reranker score** for the grounding decision. Never lower a threshold just to make a demo pass.

## ✅ Checkpoint

- [ ] 3 data-plane roles assigned to you
- [ ] Index `nakoba-rag-dev` with 4 documents
- [ ] `run_live` answered 95 ft-lb (129 Nm) with sources
- [ ] Off-topic question abstained; dealer role never got internal sources

Stuck? [Troubleshooting → Step 09](13-troubleshooting.md#step-09-rag).

Next: [10 – MCP agent tools →](10-mcp-agent-tools.md)
