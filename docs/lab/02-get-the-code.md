# Step 02: Get the code and prove it locally

[← 01 Install the tools](01-install-tools.md) · Next: [03 – Terraform remote state →](03-terraform-state.md)

**Goal:** your own copy of the repo on GitHub, all tests passing on your machine, and the model trained once **locally** (free) before you pay for Azure. **Time:** 30 minutes.

## 2.1 Clone the reference repo

```bash
mkdir -p ~/projects && cd ~/projects
git clone https://github.com/SHADRACK-NAKOBA/E2E-ML-PROJECT.git
cd E2E-ML-PROJECT
git log --oneline | head -3
```

## 2.2 Make it your own repo

You need your **own** repo: your GitHub Actions, your secrets, your OIDC trust. Don't fork. Create a new repo and push to it.

```bash
# Create an empty public repo under your account (no README) and push to it
gh repo create E2E-ML-PROJECT --public --description "End-to-end Azure MLOps + RAG + MCP platform"

git remote rename origin upstream
git remote add origin "https://github.com/$(gh api user --jq .login)/E2E-ML-PROJECT.git"
git push -u origin main

git remote -v
```

✅ **Expected:** `origin` points to **your** repo, `upstream` to the reference repo. Open `https://github.com/<you>/E2E-ML-PROJECT`: the code is there.

> Want updates from the reference later? `git fetch upstream && git merge upstream/main`.

### Put your name on the review rules

`CODEOWNERS` makes GitHub request a review from the platform owner on sensitive paths. Make that **you**:

```bash
ME=$(gh api user --jq .login)
sed -i.bak "s/@SHADRACK-NAKOBA/@$ME/g" CODEOWNERS && rm -f CODEOWNERS.bak
cat CODEOWNERS
```

(You'll commit this together with your settings in Step 03.)

## 2.3 Create the Python environment

```bash
# Windows Git Bash:
py -3.10 -m venv .venv && source .venv/Scripts/activate
# macOS / Linux:
# python3.10 -m venv .venv && source .venv/bin/activate

python --version           # must say 3.10.x
python -m pip install --upgrade pip
pip install -r requirements-dev.txt -r requirements-agentic.txt
```

✅ **Expected:** `Successfully installed ...` with no red errors (2–5 minutes).

> Every new terminal: `cd ~/projects/E2E-ML-PROJECT` and activate `.venv` again.

## 2.4 Run the same checks CI runs

```bash
ruff check src/ monitoring/ scripts/ rag/ agentic/ tests/
pytest tests/ -q
```

✅ **Expected:**

```text
All checks passed!
..........................................                               [100%]
42 passed in 2.1s
```

These tests cover the feature pipeline, the promotion gate, the RAG pipeline and eval, the authorization guardrails, the retry classifier and drift monitoring, all without Azure.

## 2.5 Train the model on your laptop (free rehearsal)

This is the exact code Azure ML will run in Step 05.

```bash
python src/generate_synthetic_data.py --rows 20000 --out data/synthetic_claims.csv
head -3 data/synthetic_claims.csv

cd src
python train.py --data_path ../data/synthetic_claims.csv --output_dir ../out/local-train
cd ..
cat out/local-train/metrics.json
```

✅ **Expected** (the data generator is seeded, so your numbers should match closely):

```text
Wrote 20000 synthetic claims to data/synthetic_claims.csv
...
Per-segment F1 (dealer_region):
...
{
  "f1": 0.4715...,
  "precision": 0.5885...,
  "recall": 0.3933...,
  "roc_auc": 0.8607...,
  "p95_inference_latency_ms": ...
}
```

What you just saw:

- **F1 ≈ 0.47, ROC-AUC ≈ 0.86.** The model ranks risk well; the 0.5 threshold trades recall for precision.
- **Per-segment F1** for every dealer region and vehicle line. The promotion gate later uses these to stop a model that is better *on average* but worse for one region.
- `data/`, `out/` and `mlruns/` are in `.gitignore`. Generated data never gets committed.

## 2.6 Read before you build (15 minutes)

Skim these so the next steps make sense:

1. [`README.md`](../../README.md): the problem and the architecture.
2. [`docs/DECISIONS.md`](../DECISIONS.md): why Terraform, why registered models, why managed endpoints, why four monitoring layers.
3. `src/train.py` and `src/score.py`: training and serving share `src/features.py`, so there's no training/serving skew.

## ✅ Checkpoint

- [ ] Your own `E2E-ML-PROJECT` repo on GitHub; `origin` = yours
- [ ] `CODEOWNERS` has your handle (not committed yet, that's fine)
- [ ] `.venv` on Python 3.10, requirements installed
- [ ] `ruff`: All checks passed · `pytest`: **42 passed**
- [ ] Local training printed F1 ≈ 0.47

Next: [03 – Terraform remote state →](03-terraform-state.md)
