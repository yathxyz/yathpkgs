import io
import json
import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from urllib.error import HTTPError

import update_scoop
from check_scoop import check

BUCKET = Path(os.environ.get("SCOOP_BUCKET", update_scoop.BUCKET))
FIXTURES = Path(__file__).with_name("fixtures")
API = "https://api.github.com/repos/yathxyz/edwin/releases/latest"
ZIP = "https://github.com/yathxyz/edwin/releases/download/v0.10.0/edwin-0.10.0-windows-x64.zip"


class ManifestTests(unittest.TestCase):
    def test_edwin_rejects_suggest_only_node_or_a_multiline_note(self):
        path = Path(self.enterContext(tempfile.TemporaryDirectory())) / "edwin.json"
        manifest = json.loads((BUCKET / path.name).read_text(encoding="utf-8"))
        suggested = manifest | {"suggest": {"Node.js": ["nodejs"]}}
        del suggested["depends"]
        for invalid, error in (
            (suggested, "must depend on nodejs"),
            (manifest | {"notes": "Daemon runtime\nRequires Node.js 24 or newer"}, "one-line runtime note"),
        ):
            with self.subTest(error=error):
                path.write_text(json.dumps(invalid), encoding="utf-8")
                with self.assertRaisesRegex(ValueError, error):
                    check(path)


class UpdateTests(unittest.TestCase):
    def setUp(self):
        self.path = Path(self.enterContext(tempfile.TemporaryDirectory())) / "edwin.json"
        self.manifest = json.loads((BUCKET / self.path.name).read_text(encoding="utf-8"))
        self.digest = (FIXTURES / "edwin-0.10.0-windows-x64.zip.sha256").read_bytes()
        self.http = self.enterContext(patch.object(update_scoop, "urlopen", side_effect=self.serve))
        self.requests = []

    def at_version(self, version):
        self.manifest["version"] = version
        self.manifest["architecture"]["64bit"] = {
            "url": ZIP.replace("0.10.0", version),
            "hash": update_scoop.UNRELEASED_HASH if version == "0.0.0" else "1" * 64,
        }
        self.path.write_text(json.dumps(self.manifest), encoding="utf-8")
        return self.path.read_bytes()

    def serve(self, request, *, timeout):
        url = request.full_url
        self.requests.append(url)
        if url == API:
            return io.BytesIO((FIXTURES / "latest-release.json").read_bytes())
        if url == ZIP + ".sha256":
            return io.BytesIO(self.digest)
        self.fail(f"unexpected request: {url}")

    def test_newer_release_updates_architecture_download(self):
        self.at_version("0.9.0")
        update_scoop.update(self.path)
        self.manifest["version"] = "0.10.0"
        self.manifest["architecture"]["64bit"] = {"url": ZIP, "hash": self.digest.decode().strip()}
        self.assertEqual(json.loads(self.path.read_bytes()), self.manifest)
        self.assertEqual(self.requests, [API, ZIP + ".sha256"])
        check(self.path)

    def test_no_release_preserves_the_unreleased_manifest(self):
        before = self.at_version("0.0.0")
        with (FIXTURES / "no-release.json").open("rb") as body:
            self.http.side_effect = HTTPError(API, 404, "Not Found", {}, body)
            update_scoop.update(self.path)
        self.assertEqual(self.path.read_bytes(), before)

    def test_same_or_older_release_does_not_fetch_a_digest(self):
        for version in ("0.10.0", "0.11.0"):
            with self.subTest(version=version):
                before = self.at_version(version)
                update_scoop.update(self.path)
                self.assertEqual(self.path.read_bytes(), before)
        self.assertEqual(self.requests, [API, API])

    def test_bad_sidecar_does_not_modify_the_manifest(self):
        before = self.at_version("0.0.0")
        self.digest += b"  edwin.zip\n"
        with self.assertRaisesRegex(ValueError, "plain SHA-256 digest"):
            update_scoop.update(self.path)
        self.assertEqual(self.path.read_bytes(), before)
