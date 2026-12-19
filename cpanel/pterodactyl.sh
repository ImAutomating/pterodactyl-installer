#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Static launcher for https://automating.pw/pterodactyl.sh
# Run on the target Linux host. Only the release-v2 branch is trusted.
set -euo pipefail

launch() {
  local url='https://github.com/ImAutomating/pterodactyl-installer/archive/refs/heads/release-v2.tar.gz'
  local tool file special
  for tool in curl tar gzip mktemp find; do
    command -v "$tool" >/dev/null || { echo "Automating requires $tool." >&2; return 1; }
  done

  work=$(mktemp -d /tmp/automating.XXXXXXXX)
  trap 'rm -rf -- "$work"' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM HUP
  echo "Automating | Fetching the latest V2 installer from GitHub..." >&2
  if ! curl -q --proto '=https' --proto-redir '=https' --retry 2 --connect-timeout 15 \
    --max-time 120 --max-filesize 16777216 -fsSL -o "$work/release.tar.gz" "$url"; then
    echo "Could not download release-v2. Check GitHub connectivity and retry." >&2
    return 1
  fi

  # One snapshot keeps every module at the same revision, even during a release.
  mkdir "$work/source"
  if ! gzip -t "$work/release.tar.gz" ||
     ! tar -xzf "$work/release.tar.gz" -C "$work/source" --strip-components=1 \
        --no-same-owner --no-same-permissions; then
    echo "Invalid or incomplete GitHub archive. Installer stopped." >&2
    return 1
  fi
  if ! special=$(find "$work/source" ! -type d ! -type f -print -quit) || [[ -n "$special" ]]; then
    echo "Unexpected file type in the installer archive." >&2
    return 1
  fi
  # Also support archives published before the move to assets/.
  local entry=assets/pteroinstaller.sh
  if [[ ! -e "$work/source/$entry" ]]; then entry=install.sh; fi
  for file in "$entry" lib/{lib,releases,verify-fqdn}.sh ui/{panel,wings,uninstall}.sh \
    installers/{panel,wings,uninstall,upgrade}.sh; do
    if [[ ! -s "$work/source/$file" ]] || ! bash -n "$work/source/$file"; then
      echo "Missing or invalid V2 installer file $file." >&2
      return 1
    fi
  done
  # Preserve the caller's stdin for the menu and forward --version, check, etc.
  bash "$work/source/$entry" "$@"
}

launch "$@"
