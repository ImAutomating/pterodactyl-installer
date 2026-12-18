#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Reviewed release assets. Change each tag and its digest together.
export SCRIPT_RELEASE="v2.0.0-rc.5"
export PANEL_MAJOR_VERSION=2
export PTERODACTYL_PANEL_VERSION=v2.0.0
export PTERODACTYL_WINGS_VERSION=v1.13.6
PANEL_SHA256=54f265d39621602fd1135ce0498e173b4546102ec255b875102d6455c956c175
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

unpack_panel() {
  local url="https://github.com/pterodactyl/panel/releases/download/$PTERODACTYL_PANEL_VERSION/panel.tar.gz"
  download_verified "$url" "$PANEL_SHA256" panel.tar.gz || return 1
  tar --no-same-owner -xzf panel.tar.gz || return 1
  rm -f panel.tar.gz
  [[ -f artisan && -f composer.lock && -f .env.example && -f public/index.php ]]
}

download_wings() {
  local digest
  case "$1" in
    amd64) digest=ce89437f232227cb7a5939e37babbdf4ec320f4b78a096ba1805840579a27ef3 ;;
    arm64) digest=49f0c89345b4f4e5197e25f6e5a36e4564feae5a0b7859118c25d401de40432a ;;
    *) return 1 ;;
  esac
  download_verified "https://github.com/pterodactyl/wings/releases/download/$PTERODACTYL_WINGS_VERSION/wings_linux_$1" "$digest" "$2"
}
