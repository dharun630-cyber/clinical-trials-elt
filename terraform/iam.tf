# Workload Identity Federation instead of a downloaded service account key.
# A JSON key is a long-lived secret that has to be stored somewhere (a
# GitHub secret) and rotated forever after; WIF lets GitHub Actions trade a
# short-lived OIDC token for GCP credentials on every run, so there is no
# standing credential to leak or rotate at all. More setup than a key, but
# it is the current recommended pattern for exactly this use case.

resource "google_iam_workload_identity_pool" "github" {
  workload_identity_pool_id = "github-actions-pool"
  display_name              = "GitHub Actions"
  depends_on                = [google_project_service.required]
}

resource "google_iam_workload_identity_pool_provider" "github" {
  workload_identity_pool_id         = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-provider"
  display_name                       = "GitHub OIDC"

  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.repository" = "assertion.repository"
  }

  # Restrict to this exact repo, so a token from any other GitHub repo
  # can never be exchanged for credentials to this pipeline.
  attribute_condition = "assertion.repository == \"${var.github_repo}\""

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

resource "google_service_account" "elt_pipeline" {
  account_id   = "elt-pipeline"
  display_name = "Clinical trials ELT pipeline (extractor + dbt)"
}

resource "google_service_account_iam_member" "github_can_impersonate" {
  service_account_id = google_service_account.elt_pipeline.name
  role                = "roles/iam.workloadIdentityUser"
  member              = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository/${var.github_repo}"
}

resource "google_project_iam_member" "elt_pipeline_bq_data" {
  project = var.project_id
  role    = "roles/bigquery.dataEditor"
  member  = "serviceAccount:${google_service_account.elt_pipeline.email}"
}

resource "google_project_iam_member" "elt_pipeline_bq_job" {
  project = var.project_id
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${google_service_account.elt_pipeline.email}"
}

resource "google_storage_bucket_iam_member" "elt_pipeline_gcs" {
  bucket = google_storage_bucket.raw_data.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.elt_pipeline.email}"
}
