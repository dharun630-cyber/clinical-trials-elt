terraform {
  required_version = ">= 1.5"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }

  backend "gcs" {
    bucket = "market-data-505312-tfstate"
    prefix = "clinical-trials-elt"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

resource "google_project_service" "cloudresourcemanager" {
  # Enabled first, on its own: IAM operations (project IAM bindings, and
  # apparently enabling sts.googleapis.com too) depend on this API being
  # active, and a project that has never had Terraform-managed IAM before
  # won't have it on already. Discovered the hard way - the fix is one
  # resource with an explicit depends_on, not a manual console click that
  # the next person to run this wouldn't know they needed.
  service            = "cloudresourcemanager.googleapis.com"
  disable_on_destroy = false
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
  depends_on         = [google_project_service.cloudresourcemanager]
}
