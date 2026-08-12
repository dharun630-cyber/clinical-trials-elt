output "raw_bucket_name" {
  value = google_storage_bucket.raw_data.name
}

output "workload_identity_provider" {
  description = "Full resource name to paste into the GitHub Actions workflow"
  value       = google_iam_workload_identity_pool_provider.github.name
}

output "service_account_email" {
  value = google_service_account.elt_pipeline.email
}

output "raw_dataset_id" {
  value = google_bigquery_dataset.raw_data.dataset_id
}

output "analytics_dataset_id" {
  value = google_bigquery_dataset.analytics.dataset_id
}
