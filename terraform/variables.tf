variable "project_id" {
  description = "GCP project ID - reuse the same one from project 1"
  type        = string
}

variable "region" {
  description = "GCP region for the bucket and dataset"
  type        = string
  default     = "us-central1"
}

variable "github_repo" {
  description = "GitHub repo allowed to assume the pipeline's identity, as \"owner/repo\""
  type        = string
}
