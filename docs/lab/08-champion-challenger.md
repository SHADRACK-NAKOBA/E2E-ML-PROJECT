# Step 08: Champion vs challenger: make the gate say yes, then no

[← 07 CI/CD](07-cicd-github-actions.md) · Next: [09 – RAG →](09-rag.md)

**Goal:** see the promotion gate **APPROVE** a better model, **BLOCK** a model that is better on average but unfair to one region, then canary-release and roll back. **Time:** 60 minutes (mostly CD runs).

## How the gate decides

`scripts/promote_challenger.py` approves only if **all** of these hold:

| Rule | Threshold |
|---|---|
| Challenger F1 **beats** champion F1 | strictly greater |
| p95 latency doesn't get worse by more than | 50 ms |
| No **dealer region** loses more F1 than | 0.03 |
| No **vehicle model line** loses more F1 than | 0.03 |

Exit `0` = APPROVED, exit `2` = BLOCKED (governance), anything else = technical failure.

## 8.1 Exercise A: a better model gets APPROVED

Change one hyperparameter on a branch: a deeper tree.

```bash
cd ~/projects/E2E-ML-PROJECT && git checkout main && git pull
git checkout -b experiment/max-depth-6
sed -i.bak 's/^  max_depth: 5$/  max_depth: 6/' jobs/train-job.yml && rm -f jobs/train-job.yml.bak
git diff jobs/train-job.yml
```

✅ The diff shows `-  max_depth: 5` / `+  max_depth: 6`.

**Rehearse it locally first (free, 1 minute).** This is the habit that saves cloud money:

```bash
cd src && python train.py --data_path ../data/synthetic_claims.csv --output_dir ../out/depth6 --max_depth 6 && cd ..
python -c "import json; print('F1', round(json.load(open('out/depth6/metrics.json'))['f1'], 4))"
```

✅ **Expected:** `F1 0.4805` (vs 0.4715 for the champion).

Ship it:

```bash
git commit -am "Experiment: max_depth 6 for the escalation-risk model"
git push -u origin experiment/max-depth-6
gh pr create --base main --title "Experiment: max_depth 6" --body "Local F1 0.4805 vs champion 0.4715."
gh pr checks --watch && gh pr merge --squash --delete-branch
```

Watch CD (Actions → CD). ✅ **Expected at the end:**

```text
Champion F1: 0.4715...
Challenger F1: 0.4805...
PROMOTION APPROVED. Challenger clears all gates.
Promotion gate result: APPROVED
The challenger passed all governance gates and is eligible for controlled promotion.
```

Note the wording: **eligible**. CD never shifts production traffic by itself. A person decides (8.3).

Write down the challenger version CD registered (Actions log, *Select immutable challenger model version*, or Studio → Models):

```bash
export CHALLENGER_VERSION=$(az ml model list --name nakoba-escalation-risk-challenger -g "$RG" -w "$WS" --query "max_by([], &to_number(version)).version" -o tsv)
echo "$CHALLENGER_VERSION"
```

## 8.2 Exercise B: better on average, unfair to one region: BLOCKED

```bash
git checkout main && git pull && git checkout -b experiment/more-trees-shallower
sed -i.bak -e 's/^  n_estimators: 300$/  n_estimators: 500/' -e 's/^  max_depth: 6$/  max_depth: 4/' jobs/train-job.yml && rm -f jobs/train-job.yml.bak
git diff jobs/train-job.yml

# local rehearsal
cd src && python train.py --data_path ../data/synthetic_claims.csv --output_dir ../out/t500d4 --n_estimators 500 --max_depth 4 && cd ..
python scripts/promote_challenger.py \
  --champion-f1 0.47152847152847155 --challenger-f1 "$(python -c "import json;print(json.load(open('out/t500d4/metrics.json'))['f1'])")" \
  --champion-p95-ms 10 --challenger-p95-ms 10 \
  --champion-dealer-region-csv out/local-train/segment_eval_dealer_region.csv \
  --challenger-dealer-region-csv out/t500d4/segment_eval_dealer_region.csv \
  --champion-vehicle-model-line-csv out/local-train/segment_eval_vehicle_model_line.csv \
  --challenger-vehicle-model-line-csv out/t500d4/segment_eval_vehicle_model_line.csv; echo "exit code: $?"
```

✅ **Expected:**

```text
PROMOTION BLOCKED:
  - dealer_region segment 'LATAM' F1 drops by 0.036 under the challenger (limit 0.030).
exit code: 2
```

Overall F1 went **up** (0.4746 > 0.4715), but dealers in LATAM would get a noticeably worse model. An "accuracy only" pipeline would have shipped it.

The local rehearsal is enough to learn the lesson. If you are not doing the optional CD run below, delete the branch:

```bash
git checkout main && git branch -D experiment/more-trees-shallower
```

> **Want to see CD block it too?** Push the branch, open a PR and merge it, then watch CD report `BLOCKED` with the LATAM reason. Afterwards, undo the change on `main` with a revert PR (this triggers one more CD run):
>
> ```bash
> git checkout main && git pull
> git checkout -b revert-t500d4 && git revert --no-edit HEAD
> git push -u origin revert-t500d4 && gh pr create --fill && gh pr checks --watch && gh pr merge --squash --delete-branch
> ```

## 8.3 (Optional) Canary release and one-command rollback

> Adds a **second** `Standard_DS2_v2` instance while it runs (needs 8 vCPU quota). Delete the challenger deployment when done.

Deploy the approved challenger next to the champion, with 0% traffic first:

```bash
az ml online-deployment create \
  --file deploy/deployment.yml \
  --name challenger \
  --endpoint-name "$ENDPOINT_NAME" \
  --set model="azureml:nakoba-escalation-risk-challenger:${CHALLENGER_VERSION}" \
  -g "$RG" -w "$WS"

# Canary: 10% of live traffic to the challenger
az ml online-endpoint update -n "$ENDPOINT_NAME" -g "$RG" -w "$WS" --traffic "champion=90 challenger=10"
az ml online-endpoint show -n "$ENDPOINT_NAME" -g "$RG" -w "$WS" --query traffic
```

✅ `{"champion": 90, "challenger": 10}`

Test the challenger directly:

```bash
az ml online-endpoint invoke -n "$ENDPOINT_NAME" --deployment-name challenger \
  --request-file deploy/sample-request.json -g "$RG" -w "$WS"
```

Something looks wrong? **Roll back with one command.** A traffic change, not a rebuild:

```bash
./scripts/rollback.sh "$ENDPOINT_NAME" "$RG" "$WS" champion
```

✅ **Expected:** `Rollback complete. Verifying traffic split:` then `{"champion": 100, "challenger": 0}`.

Clean up the challenger deployment (it bills while it exists):

```bash
az ml online-deployment delete --name challenger --endpoint-name "$ENDPOINT_NAME" -g "$RG" -w "$WS" --yes
```

## ✅ Checkpoint

- [ ] CD said **APPROVED** for `max_depth: 6`
- [ ] You saw a **BLOCKED** on LATAM fairness (locally or in CD) and can explain why it's right
- [ ] (Optional) Canary 90/10, then `rollback.sh` back to 100/0, then challenger deleted

Next: [09 – RAG on Azure OpenAI + AI Search →](09-rag.md)
