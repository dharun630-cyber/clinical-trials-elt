# Clinical Trials ELT Pipeline

A cloud-native ELT pipeline: actively-recruiting oncology trials are pulled
daily from the ClinicalTrials.gov API, landed as raw JSON in cloud storage,
queried directly by BigQuery with no load step, and modeled into
analysis-ready tables with dbt. All infrastructure is provisioned with
Terraform.

This project is deliberately not project 1's shape. Nothing here runs
continuously - it's a scheduled batch pipeline, and the interesting
decisions are about infrastructure-as-code and data modeling, not
real-time systems.

## Architecture

```
ClinicalTrials.gov API (daily)
        |
        v
   Extractor  -- GitHub Actions, scheduled
        |
        v
  GCS raw bucket  -- unmodified NDJSON, one file per extraction date
        |
        v
BigQuery external table  -- queries the GCS files directly, no load step
        |
        v
      dbt  -- staging -> intermediate -> marts, with tests
        |
        v
  BigQuery marts  -- analysis-ready tables
```

## Why it's built this way

**Raw JSON lands in GCS before anything touches it.** Same reasoning as
project 1's Redpanda topic: an unmodified copy of exactly what the API
returned means every downstream table can be rebuilt from scratch if a
transformation turns out to be wrong, instead of only ever having whatever
the last run produced.

**BigQuery reads the GCS JSON directly as an external table - there's no
separate loader.** A lot of ELT write-ups add a step whose only job is
copying GCS into a native BigQuery table before the real transformation
starts. BigQuery can query newline-delimited JSON in GCS in place, so that
step is redundant infrastructure. The external table's schema is
deliberately a single JSON column rather than relying on BigQuery's
autodetect to infer the nested `protocolSection` structure - autodetect
only samples a subset of rows and can misjudge types on a schema this
deep. dbt's staging layer flattens it explicitly and visibly instead,
using `JSON_VALUE` / `JSON_VALUE_ARRAY` against known field paths.

**GitHub Actions is the orchestrator, not Airflow or Cloud Composer.**
This pipeline is two sequential steps: extract, then transform. Airflow
exists to manage complex DAGs with branching dependencies, retries, and
backfills across many jobs - reaching for it here would be solving a
problem this project doesn't have. A scheduled GitHub Actions workflow
that runs the extractor and then `dbt run` is the right-sized tool, and it
reuses the same CI/CD muscle as project 1 instead of standing up a new
always-on service.

**Authentication uses Workload Identity Federation, not a downloaded
service account key.** A JSON key is a long-lived secret that has to be
stored as a GitHub secret and rotated forever after. WIF lets the GitHub
Actions runner trade a short-lived OIDC token for GCP credentials on every
run, scoped to this exact repository - there's no standing credential
that could leak. More Terraform to set up than pasting in a key, but it's
the current recommended pattern for this exact situation, and it's a
concrete thing to point to as a security-conscious default rather than
the expedient one.

**Terraform state lives in a GCS bucket, not on a laptop.** Local state is
the classic beginner mistake - it works fine solo, then breaks the moment
state and reality disagree because the file only ever existed on one
machine.

**dbt tests are part of the deliverable.** `not_null` and `unique` on the
trial ID, `accepted_values` on status and sponsor class - cheap to add,
and the clearest signal in the whole project that the data is being
checked, not just moved.

**Scope is oncology trials with `RECRUITING` status, not the full 500,000+
registry.** Two reasons: it keeps this at portfolio scale, and recruiting
status is exactly the kind of thing that changes day to day, which is
what makes a daily schedule a genuine choice rather than a decorative one
copied from a tutorial.

## Known data quality nuance

Some trials report month-only precision dates (e.g. `"2024-01"` with no
day). `SAFE_CAST` to `DATE` turns these into `NULL` rather than failing
the whole model - worth knowing about, not worth a workaround at this
scale. Documented in the staging model rather than silently swallowed.

## Setup

1. **Create the Terraform state bucket** (once, by hand - Terraform can't
   create the bucket it's about to store its own state in):
   ```bash
   gcloud storage buckets create gs://YOUR_PROJECT_ID-tfstate --location=us-central1
   ```
2. **Configure Terraform**: copy `terraform/terraform.tfvars.example` to
   `terraform/terraform.tfvars` and fill in your project ID and GitHub repo.
   Update the bucket name in `terraform/main.tf`'s backend block to match
   step 1.
3. **Apply**:
   ```bash
   cd terraform
   terraform init
   terraform apply
   ```
4. **Set GitHub Actions repository variables** (Settings -> Secrets and
   variables -> Actions -> Variables) from the Terraform outputs:
   - `WORKLOAD_IDENTITY_PROVIDER` <- `terraform output workload_identity_provider`
   - `SERVICE_ACCOUNT_EMAIL` <- `terraform output service_account_email`
   - `GCS_BUCKET` <- `terraform output raw_bucket_name`
   - `GCP_PROJECT_ID` <- your project ID
5. **Trigger it**: push to `main` runs the test suite; use the Actions
   tab's "Run workflow" button to trigger a real extract + transform
   without waiting for the daily schedule.

## Local development

```bash
pip install -r requirements-dev.txt
pytest tests/ -v          # extractor tests, mocked - no live API or GCP needed
cd dbt_project
dbt parse                 # validates models/tests/sources without a live warehouse
```

Running `dbt run` for real locally needs `gcloud auth application-default
login` and a `~/.dbt/profiles.yml` pointed at your own project - the CI
profile in `.github/dbt/profiles.yml` is for the GitHub Actions runner
specifically.

## Known limitations / v2

- Extraction is a full re-pull each run, not incremental. The API supports
  filtering by last-update date, which would cut both runtime and the
  data actually re-scanned - documented here as the obvious next step
  rather than built now, to keep v1 scope tight.
- No BI layer connected yet (Looker Studio would be a natural, free choice
  given everything's already in BigQuery).
- Terraform is a single flat configuration. A team-scale version would
  split this into modules and separate state per environment - reasonable
  overkill for a one-person portfolio project, worth naming as the
  difference between "correct for this scale" and "correct for a team."

## Stack

Python 3.12 - Terraform (`hashicorp/google` provider) - Google Cloud
Storage - BigQuery (external tables) - dbt-core / dbt-bigquery - GitHub
Actions - Workload Identity Federation
