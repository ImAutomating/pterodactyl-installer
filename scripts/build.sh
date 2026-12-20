#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Automating
# Build both the standalone installer and the one-time cPanel launcher.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/.."
out=dist
mkdir -p "$out"
tmp=$(mktemp "$out/.build.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT
{
  cat <<'HEADER'
#!/usr/bin/env bash
# Automating | https://automating.pw/pterodactyl.sh
# V2 modifications © 2026 Automating
# Original installer © 2018–2026 Vilhelm Prytz and contributors
# https://github.com/ImAutomating/pterodactyl-installer
# GPL-3.0-or-later. Includes the installer sources and licence below.
set -eo pipefail
bundle=$(mktemp -d)
trap 'rm -rf -- "$bundle"' EXIT
mkdir -p "$bundle"/{assets,configs,docs,installers,lib,tests,ui}
HEADER
  for path in assets/pteroinstaller.sh lib/*.sh lib/latest.py installers/{panel,upgrade,update,wings,uninstall}.sh ui/*.sh tests/{check-updates,update}.sh configs/* docs/RECOVERY.md docs/UPDATE-RECOVERY.md LICENSE; do
    [[ -f "$path" && ! -L "$path" && "$path" =~ ^[a-zA-Z0-9_./-]+$ ]]
    if grep -qxF AUTOMATING_FILE_END "$path"; then exit 1; fi
    printf "cat > \"\$bundle/%s\" <<'AUTOMATING_FILE_END'\n" "$path"
    cat "$path"
    if [[ -n "$(tail -c 1 "$path")" ]]; then printf '\n'; fi
    echo AUTOMATING_FILE_END
  done
  # shellcheck disable=SC2016
  echo 'bash "$bundle/assets/pteroinstaller.sh" "$@"'
} > "$tmp"
bash -n "$tmp"
chmod 0644 "$tmp"
mv "$tmp" "$out/pterodactyl.sh"
(cd "$out" && sha256sum pterodactyl.sh > pterodactyl.sh.sha256)

mkdir -p "$out/cpanel"
install -m 0644 cpanel/pterodactyl.sh "$out/cpanel/pterodactyl.sh"
(cd "$out/cpanel" && sha256sum pterodactyl.sh > pterodactyl.sh.sha256)
