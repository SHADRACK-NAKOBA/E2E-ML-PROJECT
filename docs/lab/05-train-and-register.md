# Step 05: Train and register the champion model on Azure ML

[← 04 Provision](04-provision-infrastructure.md) · Next: [06 – Deploy the endpoint →](06-deploy-endpoint.md)

**Goal:** a training **job** (not a notebook) with full lineage, and the resulting model registered as `nakoba-escalation-risk` **version 1**. This is the *champion* every later model must beat. **Time:** 45 minutes (the first image build is the slow part).

```bash
cd ~/projects/E2E-ML-PROJECT && source .venv/Scripts/activate 2>/dev/null || source .venv/bin/activate
source scripts/lab_env.sh
echo "RG=$RG WS=$WS"     # both must be non-empty. Empty values cause confusing "API version" errors
```

## 5.1 Register the training/serving environment

```bash
az ml environment create --file environments/train-env.yml -g "$RG" -w "$WS"
```

✅ **Expected:** JSON with `"name": "nakoba-train-env"` and `"version": "3"`.

What this is: a **pinned** Docker image (`environments/Dockerfile` + `conda.yml`) used for training **and** serving, so "which exact libraries served model v1" is never a guess. Azure builds it into your ACR the first time a job uses it.

## 5.2 Generate and register the training data

```bash
python src/generate_synthetic_data.py --rows 20000 --out data/synthetic_claims.csv

az ml data create \
  --name nakoba-synthetic-claims --version 1 \
  --path data/synthetic_claims.csv --type uri_file \
  -g "$RG" -w "$WS"
```

✅ **Expected:** JSON with `"name": "nakoba-synthetic-claims"`, `"version": "1"`.

A registered data asset is **immutable**: version 1 will always mean exactly these 20,000 rows.

## 5.3 Submit the training job

```bash
export JOB_NAME=$(az ml job create --file jobs/train-job.yml -g "$RG" -w "$WS" --query name -o tsv)
echo "Training job: $JOB_NAME"
```

Watch it (polling is more reliable than `--stream`, which can throw a local `Incorrect padding` error on Windows while the job is fine):

```bash
while true; do
  STATUS=$(az ml job show -n "$JOB_NAME" -g "$RG" -w "$WS" --query status -o tsv)
  echo "$(date +%H:%M:%S)  $STATUS"
  case "$STATUS" in Completed|Failed|Canceled) break;; esac
  sleep 30
done
```

✅ **Expected progression:** `NotStarted` → `Preparing` (image build, **10–20 min the first time**) → `Queued` (cluster scales from 0 to 1) → `Running` → **`Completed`**.

**Watch it in the studio too:** Azure ML studio → **Jobs** → experiment `nakoba-escalation-risk` → your job. Look at **Overview** (code snapshot, environment, inputs), **Metrics** (f1, roc_auc) and **Outputs + logs** → `user_logs/std_log.txt`.

## 5.4 Look at the metrics

```bash
rm -rf out/train-job
az ml job download --name "$JOB_NAME" --output-name evaluation_output --download-path out/train-job -g "$RG" -w "$WS"
cat "$(find out/train-job -name metrics.json | head -1)"
```

✅ **Expected:** the same numbers as your laptop in Step 02 (**F1 ≈ 0.47, ROC-AUC ≈ 0.86**). Same code, same data, same pinned libraries.

> Use `--output-name evaluation_output`, not `--all`; `--all` misbehaves with this job layout.

## 5.5 Register the champion (version 1)

```bash
az ml model create \
  --name nakoba-escalation-risk \
  --version 1 \
  --path "azureml://jobs/${JOB_NAME}/outputs/artifacts/paths/model/" \
  --type mlflow_model \
  --description "Champion: escalation-risk classifier trained by job ${JOB_NAME}" \
  --tags stage=champion source_job="$JOB_NAME" registered_by="$(az account show --query user.name -o tsv)" \
  -g "$RG" -w "$WS"
```

✅ **Expected:** JSON with `"name": "nakoba-escalation-risk"`, `"version": "1"`, and your tags.

> `jobs/model-registration.yml` documents the *intended* registry metadata, but its `${{job_name}}` / `${{metrics.f1}}` placeholders are **not** expanded by the CLI. Register with the command above (the same pattern CD uses).

**Studio check:** **Models** → `nakoba-escalation-risk` → version 1 → **Jobs** tab links back to the exact training run. That's lineage: model → job → code snapshot + environment + data version.

## ✅ Checkpoint

- [ ] Environment `nakoba-train-env:3` registered
- [ ] Data `nakoba-synthetic-claims:1` registered
- [ ] Training job **Completed**; metrics F1 ≈ 0.47
- [ ] Model `nakoba-escalation-risk:1` registered with tags
- [ ] Cluster back to 0 nodes after ~15 min idle (Studio → Compute)

Stuck? [Troubleshooting → Step 05](13-troubleshooting.md#step-05-train-and-register).

Next: [06 – Deploy the managed online endpoint →](06-deploy-endpoint.md)
