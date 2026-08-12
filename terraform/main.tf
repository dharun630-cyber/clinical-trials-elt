terraform {
  required_version = ">= 1.5"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }

  # Remote state, not local - state living only on one laptop is the classic
  # Terraform mistake, and it breaks the moment state and reality disagree.
  # Create this bucket once, by hand, before the first `terraform init`:
  #   gcloud storage buckets create gs://YOUR_PROJECT_ID-tfstate --location=us-central1
  backend "gcs" {
    bucket = "REPLACE_WITH_YOUR_PROJECT_ID-tfstate"
    prefix = "clinical-trials-elt"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

resource "google_project_service" "required" {
  for_each = toset([
    "bigquery.googleapis.com",
    "storage.googleapis.com",
    "iamcredentials.googleapis.com",
    "sts.googleapis.com",
  ])
  service            = each.key
  disable_on_destroy = false
}
