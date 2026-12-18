#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Automating
export SCRIPT_RELEASE="v2.0.0-rc.8"
export AUTOMATING_CREDIT="V2 modifications © 2026 Automating"
export ORIGINAL_CREDIT="Original installer © 2018–2026 Vilhelm Prytz and contributors"
export PANEL_MAJOR_VERSION=2
# Keep the reviewed V1 migration independent of new installs and routine updates.
export MIGRATION_PANEL_VERSION=v2.0.0
MIGRATION_PANEL_SHA256=54f265d39621602fd1135ce0498e173b4546102ec255b875102d6455c956c175
V1_REQUIRED=1.15.3
export V1_REQUIRED

download_verified() {
  local url=$1 digest=$2 file=$3
  curl -q --proto '=https' --proto-redir '=https' --retry 3 --connect-timeout 20 -fsSL -o "$file" "$url" || return 1
  printf '%s  %s\n' "$digest" "$file" | sha256sum --check --status || {
    echo "Download verification failed for $url" >&2
    return 1
  }
}

latest_release() {
  command -v python3 >/dev/null || {
    echo "Install Python 3 to look up stable releases on GitHub." >&2
    return 1
  }
  python3 -I "$INSTALLER_DIR/lib/latest.py" "$1" "$ARCH"
}

# Pass the exact version and digest through the prompts into the installation
# process. Never query a moving release a second time after confirmation.
select_fresh_release() {
  local component=$1 info=${2:-} major
  case "$component" in
    panel) major=2 ;;
    wings) major=1 ;;
    *) return 1 ;;
  esac
  if [[ -z "$info" ]]; then
    info=$(latest_release "$component") || return 1
  fi
  if [[ ! "$info" =~ ^([0-9]+\.[0-9]+\.[0-9]+)\ ([0-9a-f]{64})$ ]]; then
    echo "Invalid $component release metadata. Installation stopped." >&2
    return 1
  fi
  fresh_version=${BASH_REMATCH[1]}
  fresh_digest=${BASH_REMATCH[2]}
  [[ "${fresh_version%%.*}" == "$major" ]] || {
    echo "Unsupported $component release. Expected $major.x." >&2
    return 1
  }
}

download_asset() {
  local component=$1 version=$2 digest=$3 file=$4 name
  case "$component" in
    panel) name=panel.tar.gz ;;
    wings)
      [[ "$ARCH" == amd64 || "$ARCH" == arm64 ]] || return 1
      name="wings_linux_$ARCH"
      ;;
    *) return 1 ;;
  esac
  download_verified "https://github.com/pterodactyl/$component/releases/download/v$version/$name" "$digest" "$file"
}

# Only called inside a fresh installer process, after its interactive confirmation.
fetch_fresh_asset() {
  select_fresh_release "$1" "${2:-}" || return 1
  fresh_file=$(mktemp /tmp/automating-asset.XXXXXXXX) || return 1
  trap 'rm -f -- "$fresh_file"' EXIT
  echo "* Downloading and verifying $1 v$fresh_version..."
  download_asset "$1" "$fresh_version" "$fresh_digest" "$fresh_file" || return 1
}

extract_panel() {
  tar --no-same-owner -xzf "$1" || return 1
  [[ -f artisan && -f composer.lock && -f .env.example && -f public/index.php ]]
}

unpack_panel() {
  download_asset panel "${MIGRATION_PANEL_VERSION#v}" "$MIGRATION_PANEL_SHA256" panel.tar.gz || return 1
  extract_panel panel.tar.gz || return 1
  rm -f panel.tar.gz
}
