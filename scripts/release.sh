#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Automating
# Test locally by default. Publish an exact tested commit only on explicit request.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $# -eq 0 ]]; then
  bash tests/run.sh
  echo "Standalone build in dist/. The one-time cPanel launcher is in dist/cpanel/."
  cat dist/cpanel/pterodactyl.sh.sha256
  exit 0
fi
if [[ $# -ne 1 || $1 != --publish ]]; then
  echo "Usage: bash scripts/release.sh [--publish]" >&2
  exit 2
fi
if [[ -n "$(git status --porcelain)" ]]; then
  echo "Commit or set aside local changes before publishing." >&2
  exit 1
fi
revision=$(git rev-parse --verify HEAD)
checkout=$(mktemp -d)
trap 'rm -rf -- "$checkout"' EXIT
git archive "$revision" | tar -xf - -C "$checkout"
(cd "$checkout" && bash tests/run.sh)
# A normal fast-forward push preserves concurrent releases. Never force this ref.
git push https://github.com/ImAutomating/pterodactyl-installer.git "$revision:refs/heads/release-v2"
echo "Published $revision to release-v2."
