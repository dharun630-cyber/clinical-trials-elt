import json
import sys
from pathlib import Path
from unittest.mock import MagicMock, patch

sys.path.append(str(Path(__file__).resolve().parent.parent))

from extractor.extract import fetch_pages, main


def _mock_response(studies, next_token=None):
    resp = MagicMock()
    resp.raise_for_status.return_value = None
    body = {"studies": studies}
    if next_token:
        body["nextPageToken"] = next_token
    resp.json.return_value = body
    return resp


@patch("extractor.extract.requests.get")
def test_fetch_pages_follows_pagination(mock_get):
    page1 = _mock_response(
        [{"protocolSection": {"identificationModule": {"nctId": "NCT1"}}}], next_token="tok2"
    )
    page2 = _mock_response([{"protocolSection": {"identificationModule": {"nctId": "NCT2"}}}])
    mock_get.side_effect = [page1, page2]

    pages = list(fetch_pages())

    assert len(pages) == 2
    assert mock_get.call_count == 2
    # the second request should carry the pageToken returned by the first
    assert mock_get.call_args_list[1].kwargs["params"]["pageToken"] == "tok2"


@patch("extractor.extract.GCS_BUCKET", "test-bucket")
@patch("extractor.extract.storage.Client")
@patch("extractor.extract.requests.get")
def test_main_wraps_each_study_and_writes_ndjson(mock_get, mock_storage_client):
    study = {"protocolSection": {"identificationModule": {"nctId": "NCT1"}}}
    mock_get.return_value = _mock_response([study])

    uploaded = {}

    def _capture_upload(path, content_type=None):
        with open(path) as f:
            uploaded["content"] = f.read()

    mock_blob = MagicMock()
    mock_blob.upload_from_filename.side_effect = _capture_upload
    mock_bucket = MagicMock()
    mock_bucket.blob.return_value = mock_blob
    mock_storage_client.return_value.bucket.return_value = mock_bucket

    main()

    lines = uploaded["content"].strip().split("\n")
    assert len(lines) == 1
    assert json.loads(lines[0]) == {"data": study}
