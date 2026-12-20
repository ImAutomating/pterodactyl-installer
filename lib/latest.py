#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Automating
"""Resolve stable releases within the supported major. No shell input or URLs from API responses."""
import json
import re
import subprocess
import sys


def pages(component):
    page = 1
    while True:
        url = f"https://api.github.com/repos/pterodactyl/{component}/releases?per_page=100&page={page}"
        data = subprocess.check_output([
            "curl", "-q", "--proto", "=https", "--retry", "2", "--connect-timeout", "15",
            "--max-time", "60", "-fsS", "-H", "Accept: application/vnd.github+json", url,
        ])
        entries = json.loads(data)
        if not isinstance(entries, list):
            raise ValueError("invalid release list")
        yield from entries
        if len(entries) < 100:
            return
        page += 1


def latest(component, arch, releases):
    major, filename = {"panel": (2, "panel.tar.gz"), "wings": (1, f"wings_linux_{arch}")}[component]
    candidates = {}
    for release in releases:
        tag = release["tag_name"]
        if release["draft"] is not False or release["prerelease"] is not False:
            continue
        if re.fullmatch(rf"v{major}\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)", tag):
            candidates[tuple(map(int, tag[1:].split(".")))] = release
    if not candidates:
        raise ValueError(f"no stable {major}.x release available")
    release = candidates[max(candidates)]
    assets = [asset for asset in release["assets"] if asset["name"] == filename]
    if len(assets) != 1 or assets[0].get("state") != "uploaded":
        raise ValueError(f"missing or ambiguous release asset {filename}")
    digest = assets[0].get("digest") or ""
    if not re.fullmatch(r"sha256:[0-9a-f]{64}", digest):
        raise ValueError(f"no usable SHA-256 digest for {filename}")
    return release["tag_name"][1:], digest[7:]


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] not in ("panel", "wings") or sys.argv[2] not in ("amd64", "arm64"):
        sys.exit("Expected panel or wings and amd64 or arm64.")
    try:
        print(*latest(sys.argv[1], sys.argv[2], pages(sys.argv[1])))
    except (OSError, ValueError, KeyError, TypeError, AttributeError, subprocess.CalledProcessError) as error:
        sys.exit(f"Cannot check {sys.argv[1]} releases on GitHub. {error}")
