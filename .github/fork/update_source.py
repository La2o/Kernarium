#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""update_source.py releases.json out.json SOURCE_URL -- this fork's source for Feather, AltStore and SideStore.

Every release the IPA workflow publishes is tagged la2o-<official version>-<run> and carries Andarium.ipa. The source lists
all of them, newest first, so the older ones stay a tap away. It is written from the Releases API after each upload.
"""
import json
import re
import sys
from pathlib import Path

REPO = "La2o/Kernarium"
ICON = "https://raw.githubusercontent.com/imxieyi/Kernarium/main/sideload/andarium.png"
IPA = "Andarium.ipa"
TAG = re.compile(r"la2o-(\d+(?:\.\d+)*)-(\d+)")
# The build number of each official Andarium: this fork's builds keep it, and a source has to name the one in the app.
BASE_BUILDS = {"1.4": "27"}
MIN_IOS = "26.0"
WHATS_NEW_END = "<!-- end of what's new -->"
DESCRIPTION = (
    "Andarium runs the Android system on iPhone and iPad. This is La2o's version of Andarium by imxieyi "
    "(github.com/imxieyi/Kernarium), with fixes for games on top. It is not the official app.\n\n"
    "It needs iOS 26 or later and an A14 chip or later. It installs over the official Andarium when both are signed with the "
    "same certificate, and keeps its virtual machines. Every build stays listed.\n\n"
    "Guide and problem reports: github.com/La2o/Kernarium"
)
REPORT = "Problems? github.com/La2o/Kernarium/issues"


def whats_new(body: str) -> str:
    head = body.split(WHATS_NEW_END, 1)[0] if WHATS_NEW_END in body else ""
    lines = [line.strip() for line in head.splitlines() if line.strip().startswith("- ")]
    return "What's new:\n" + "\n".join(lines or ["- Fixes and improvements."]) + "\n\n" + REPORT


def generate(releases: list, source_url: str) -> dict:
    versions = []
    for release in releases:
        match = TAG.fullmatch(release.get("tag_name", ""))
        if not match or release.get("draft"):
            continue
        base, run = match.group(1), int(match.group(2))
        assets = [a for a in release.get("assets", []) if a.get("name") == IPA and a.get("state", "uploaded") == "uploaded"]
        if len(assets) != 1 or not assets[0].get("size"):
            continue
        if base not in BASE_BUILDS:
            raise SystemExit(f"add Andarium {base}'s build number to BASE_BUILDS")
        versions.append((run, {
            "version": f"{base}.{run}",
            "buildVersion": BASE_BUILDS[base],
            "date": release["published_at"],
            "localizedDescription": whats_new((release.get("body") or "").strip())[:4000],
            "downloadURL": assets[0]["browser_download_url"],
            "size": assets[0]["size"],
            "minOSVersion": MIN_IOS,
        }))
    if not versions:
        raise SystemExit("no published la2o-<version>-<run> release with " + IPA)
    listed = [version for _, version in sorted(versions, key=lambda item: item[0], reverse=True)]
    latest = listed[0]
    return {
        "name": "Andarium (La2o fork)",
        "identifier": "com.la2o.kernarium",
        "sourceURL": source_url,
        "subtitle": "La2o's version of Andarium",
        "iconURL": ICON,
        "website": f"https://github.com/{REPO}",
        "apps": [{
            "name": "Andarium (La2o fork)",
            "bundleIdentifier": "com.imxieyi.andarium",
            "developerName": "imxieyi (Andarium), La2o (fork)",
            "subtitle": "Android on iPhone and iPad, with fixes for games",
            "localizedDescription": DESCRIPTION,
            "iconURL": ICON,
            "category": "utilities",
            "version": latest["version"],
            "buildVersion": latest["buildVersion"],
            "versionDate": latest["date"],
            "downloadURL": latest["downloadURL"],
            "size": latest["size"],
            "versions": listed,
            "appPermissions": {},
        }],
        "news": [],
    }


def read_pages(text: str) -> list:
    """`gh api --paginate` writes one JSON array per page, one after another: all of them, as one list."""
    out, decoder, i = [], json.JSONDecoder(), 0
    while text[i:].strip():
        i += len(text[i:]) - len(text[i:].lstrip())
        page, i = decoder.raw_decode(text, i)
        out += page
    return out


def main() -> None:
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    document = generate(read_pages(Path(sys.argv[1]).read_text(encoding="utf-8")), sys.argv[3])
    Path(sys.argv[2]).write_text(json.dumps(document, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    app = document["apps"][0]
    print(f"source {sys.argv[3]}: latest {app['version']}, {len(app['versions'])} build(s)")


if __name__ == "__main__":
    main()
