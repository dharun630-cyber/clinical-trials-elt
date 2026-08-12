"""Extractor: pulls actively-recruiting oncology trials from the
ClinicalTrials.gov API v2 and lands them as newline-delimited JSON in GCS -
one line per trial, wrapped as {"data": <study>}, ready for a BigQuery
external table to query directly with no separate load step.

Scoped to a single condition and status (RECRUITING) rather than the full
500,000+ study registry, both to keep this at portfolio scale and because
"recruiting" status is exactly the kind of thing that changes day to day -
which is what makes a daily schedule a genuine choice rather than a
decorative one.
"""
from __future__ import annotations

import datetime
import json
import logging
import os
import tempfile

import requests
from google.cloud import storage

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
log = logging.getLogger("extractor")

API_URL = "https://clinicaltrials.gov/api/v2/studies"
CONDITION_QUERY = os.getenv("CONDITION_QUERY", "cancer")
STATUS_FILTER = os.getenv("STATUS_FILTER", "RECRUITING")
PAGE_SIZE = int(os.getenv("PAGE_SIZE", "1000"))
GCS_BUCKET = os.getenv("GCS_BUCKET")
REQUEST_TIMEOUT_S = 30


def fetch_pages():
    """Yields one API response page at a time, following nextPageToken."""
    page_token = None
    while True:
        params = {
            "query.cond": CONDITION_QUERY,
            "filter.overallStatus": STATUS_FILTER,
            "pageSize": PAGE_SIZE,
            "format": "json",
        }
        if page_token:
            params["pageToken"] = page_token

        resp = requests.get(API_URL, params=params, timeout=REQUEST_TIMEOUT_S)
        resp.raise_for_status()
        data = resp.json()
        yield data

        page_token = data.get("nextPageToken")
        if not page_token:
            break


def main() -> None:
    if not GCS_BUCKET:
        raise SystemExit("set GCS_BUCKET")

    extraction_date = datetime.date.today().isoformat()
    total = 0

    # Write to a local temp file first rather than buffering every study in
    # memory - keeps this correct regardless of how many trials the query
    # matches, without needing to think about it.
    with tempfile.NamedTemporaryFile(mode="w", suffix=".jsonl", delete=False) as tmp:
        for page_num, page in enumerate(fetch_pages(), start=1):
            studies = page.get("studies", [])
            for study in studies:
                tmp.write(json.dumps({"data": study}) + "\n")
                total += 1
            log.info("page %d: %d studies (running total %d)", page_num, len(studies), total)
        tmp_path = tmp.name

    client = storage.Client()
    bucket = client.bucket(GCS_BUCKET)
    blob_path = f"raw/clinical_trials/dt={extraction_date}/studies.jsonl"
    bucket.blob(blob_path).upload_from_filename(tmp_path, content_type="application/json")
    os.unlink(tmp_path)

    log.info("wrote %d studies to gs://%s/%s", total, GCS_BUCKET, blob_path)


if __name__ == "__main__":
    main()
