import json
import re
import sys
from pathlib import Path

from update_scoop import UNRELEASED_HASH, download_blocks, https_url, render_url, url_list


def require(condition, message):
    if not condition:
        raise ValueError(message)


def check(path):
    manifest = json.loads(path.read_text(encoding="utf-8"))
    is_edwin = path.name == "edwin.json"
    if is_edwin:
        require(manifest.get("depends") == "nodejs", "Edwin must depend on nodejs")
        notes = manifest.get("notes")
        require(
            isinstance(notes, str) and notes.strip() and notes.splitlines() == [notes],
            "Edwin must have a one-line runtime note",
        )
    for field in ("version", "description"):
        require(isinstance(manifest[field], str) and manifest[field].strip(), f"invalid {field}")
    https_url(manifest["homepage"])
    license_id = manifest["license"]
    if isinstance(license_id, dict):
        if "url" in license_id:
            https_url(license_id["url"])
        license_id = license_id["identifier"]
    require(isinstance(license_id, str) and license_id.strip(), "invalid license")

    checkver = manifest.get("checkver")
    managed = isinstance(checkver, dict) and "github" in checkver
    if isinstance(checkver, dict):
        for key in ("github", "url"):
            if key in checkver:
                https_url(checkver[key])

    version = manifest["version"]
    unreleased = is_edwin and version == "0.0.0"
    blocks = list(download_blocks(manifest))
    require(blocks, "missing download URL and hash")
    for download, auto in blocks:
        urls = [https_url(url) for url in url_list(download["url"])]
        hashes = download["hash"]
        hashes = [hashes] if isinstance(hashes, str) else hashes
        require(isinstance(hashes, list) and len(hashes) == len(urls), "expected one hash per URL")
        for digest in hashes:
            require((digest == UNRELEASED_HASH) == unreleased, "unreleased hash is reserved for Edwin 0.0.0")
            require(isinstance(digest, str) and re.fullmatch(r"[0-9a-fA-F]{64}", digest), "invalid SHA-256 hash")

        if managed or "autoupdate" in manifest:
            rendered = [render_url(template, version) for template in url_list(auto["url"])]
            require(rendered == urls, "autoupdate URL does not match current download URL")
            hash_spec = auto["hash"] if managed else auto.get("hash", {})
            if managed or (isinstance(hash_spec, dict) and "url" in hash_spec):
                for url in urls:
                    render_url(hash_spec["url"], version, url)

    if unreleased:
        print(f"{path.name}: not released yet (version {version}, placeholder SHA-256)")


if __name__ == "__main__":
    for path in sorted(Path(sys.argv[1]).glob("*.json")):
        try:
            check(path)
        except (ValueError, KeyError, TypeError, AttributeError) as error:
            sys.exit(f"{path.name}: {error}")
