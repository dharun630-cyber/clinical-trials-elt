# Two datasets: raw_data holds only the external table pointing at GCS,
# analytics is where dbt materialises staging/intermediate/mart models.
# Keeping them separate mirrors the raw-vs-transformed split in storage.

resource "google_bigquery_dataset" "raw_data" {
  dataset_id = "raw_data"
  location   = var.region
  depends_on = [google_project_service.required]
}

resource "google_bigquery_dataset" "analytics" {
  dataset_id = "analytics"
  location   = var.region
  depends_on = [google_project_service.required]
}

# External table over the NDJSON the extractor writes to GCS. No load step,
# no separate copy of the data living inside BigQuery - queries read the
# files in place. Schema is deliberately a single JSON column rather than
# relying on autodetect to infer the nested protocolSection structure;
# autodetect only samples a subset of rows and can misinfer types on a
# schema this deep, where dbt's staging layer does the flattening
# explicitly and visibly instead.
resource "google_bigquery_table" "clinical_trials_raw" {
  dataset_id = google_bigquery_dataset.raw_data.dataset_id
  table_id   = "clinical_trials_raw"

  deletion_protection = false

  external_data_configuration {
    source_format = "NEWLINE_DELIMITED_JSON"
    source_uris   = ["gs://${google_storage_bucket.raw_data.name}/raw/clinical_trials/*"]
    autodetect    = false

    schema = jsonencode([
      { name = "data", type = "JSON", mode = "NULLABLE" }
    ])
  }
}
