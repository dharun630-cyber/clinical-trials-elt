# Raw layer: exactly what the API returned, unmodified. Keeping this
# separate from the warehouse means every downstream table can be rebuilt
# from scratch if a transformation turns out to be wrong - the same
# reasoning as landing raw events before processing in project 1.
resource "google_storage_bucket" "raw_data" {
  name          = "${var.project_id}-clinical-trials-raw"
  location      = var.region
  force_destroy = false

  uniform_bucket_level_access = true

  lifecycle_rule {
    condition {
      age = 90
    }
    action {
      type = "Delete"
    }
  }

  depends_on = [google_project_service.required]
}
