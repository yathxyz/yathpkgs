#!/usr/bin/env python3
import json
import os
import re
import sys
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import urlsplit
from urllib.request import Request, urlopen

BUCKET = Path(__file__).resolve().parent.parent / "bucket"
UNRELEASED_HASH = "0" * 64


def https_url(url):
    if not isinstance(url, str) or "$" in url or any(c.isspace() for c in url):
        raise ValueError(f"expected an HTTPS URL, got {url!r}")
    parsed = urlsplit(url)
    if parsed.scheme != "https" or not parsed.hostname:
        raise ValueError(f"expected an HTTPS URL, got {url!r}")
    return url


def download_blocks(manifest):
    auto = manifest.get("autoupdate", {})
    top_level = "url" in manifest or "hash" in manifest
    if top_level:
        yield manifest, auto
    for arch, download in manifest.get("architecture", {}).items():
        if not top_level or "url" in download or "hash" in download:
            yield download, auto | auto.get("architecture", {}).get(arch, {})


def url_list(value):
    if isinstance(value, str):
        return [value]
    if isinstance(value, list) and value and all(isinstance(item, str) for item in value):
        return value
    raise ValueError("expected a URL or a nonempty array of URLs")

def render_url(template, version, url=None):
    rendered = template.replace("$version", version)
    return https_url(rendered if url is None else rendered.replace("$url", url))


def version_key(version):
    if not re.fullmatch(r"[0-9]+(?:\.[0-9]+)*", version):
        raise ValueError(f"expected a dotted numeric version, got {version!r}")
    return tuple(map(int, re.sub(r"(?:\.0+)+$", "", version).split(".")))


def fetch(url, headers=None):
    with urlopen(Request(https_url(url), headers=headers or {}), timeout=30) as response:
        return response.read()


def update(path):
    manifest = json.loads(path.read_text(encoding="utf-8"))
    github = manifest.get("checkver", {})
    if not isinstance(github, dict) or "github" not in github:
        return
    repo = re.fullmatch(r"https://github\.com/([\w.-]+/[\w.-]+)/?", github["github"])
    if not repo:
        raise ValueError("checkver.github must be an HTTPS GitHub repository URL")

    headers = {"Accept": "application/vnd.github+json"}
    if token := os.environ.get("GH_TOKEN"):
        headers["Authorization"] = f"Bearer {token}"
    try:
        release = json.loads(fetch(f"https://api.github.com/repos/{repo[1]}/releases/latest", headers))
    except HTTPError as error:
        if error.code != 404:
            raise
        print(f"{path.stem}: no published release", flush=True)
        return

    old = manifest["version"]
    tag = release["tag_name"]
    if not tag.startswith("v"):
        raise ValueError(f"expected a vVERSION release tag, got {tag!r}")
    new = tag[1:]
    if version_key(new) <= version_key(old):
        return

    blocks = list(download_blocks(manifest))
    if not blocks:
        raise ValueError("no downloads to update")
    for download, auto in blocks:
        templates = auto["url"]
        urls = [render_url(template, new) for template in url_list(templates)]
        hashes = []
        for url in urls:
            digest_url = render_url(auto["hash"]["url"], new, url)
            digest = fetch(digest_url).decode("ascii").rstrip("\r\n")
            if not re.fullmatch(r"[0-9a-f]{64}", digest) or digest == UNRELEASED_HASH:
                raise ValueError(f"expected a plain SHA-256 digest at {digest_url}")
            hashes.append(digest)
        download["url"], download["hash"] = (urls[0], hashes[0]) if isinstance(templates, str) else (urls, hashes)

    manifest["version"] = new
    path.write_text(json.dumps(manifest, indent=4, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"{path.stem}: {old} → {new}", flush=True)


if __name__ == "__main__":
    for path in sorted(BUCKET.glob("*.json")):
        try:
            update(path)
        except (OSError, ValueError, KeyError, TypeError) as error:
            sys.exit(f"{path}: {error}")
