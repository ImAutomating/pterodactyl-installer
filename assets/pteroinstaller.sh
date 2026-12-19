#!/bin/bash

set -e -o pipefail

######################################################################################
#                                                                                    #
# Project 'pterodactyl-installer'                                                    #
#                                                                                    #
# Copyright (C) 2026 Automating (V2 modifications)                                   #
# Copyright (C) 2018 - 2026, Vilhelm Prytz, <vilhelm@prytznet.se>                    #
#                                                                                    #
#   This program is free software: you can redistribute it and/or modify             #
#   it under the terms of the GNU General Public License as published by             #
#   the Free Software Foundation, either version 3 of the License, or                #
#   (at your option) any later version.                                              #
#                                                                                    #
#   This program is distributed in the hope that it will be useful,                  #
#   but WITHOUT ANY WARRANTY; without even the implied warranty of                   #
#   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the                    #
#   GNU General Public License for more details.                                     #
#                                                                                    #
#   You should have received a copy of the GNU General Public License                #
#   along with this program.  If not, see <https://www.gnu.org/licenses/>.           #
#                                                                                    #
# https://github.com/pterodactyl-installer/pterodactyl-installer/blob/master/LICENSE #
#                                                                                    #
# This script is not associated with the official Pterodactyl Project.               #
# https://github.com/pterodactyl-installer/pterodactyl-installer                     #
#                                                                                    #
######################################################################################

# Modified by Automating, 2026-12-18. No remote installer modules.
dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
# shellcheck source=lib/releases.sh
source "$dir/lib/releases.sh"
usage() {
  echo "Automating $SCRIPT_RELEASE  |  https://automating.pw/pterodactyl.sh"
  echo "$AUTOMATING_CREDIT"
  echo "$ORIGINAL_CREDIT"
  echo "Fresh installs use the latest stable Panel 2.x and Wings 1.x releases."
  echo "Usage: bash pterodactyl.sh [panel|wings|both|check|upgrade|updates|update-panel|update-wings|update-both|uninstall|--test-updates|--version|--help]"
  echo "Use --test-updates to simulate updates in temporary files without root."
  echo "Run without arguments for a menu. Check inspects a native V1 install without upgrading."
}
[[ $# -le 1 ]] || { usage; exit 2; }
case "${1:-}" in
  --help|-h|--version) usage; exit 0 ;;
  --test-updates)
    echo "Automating $SCRIPT_RELEASE | Simulating Panel and Wings updates with temporary files."
    echo "GitHub releases, database operations and services are simulated."
    cd "$dir"
    exec env -i PATH=/usr/bin:/bin LC_ALL=C bash tests/check-updates.sh
    ;;
  panel|wings|both|check|upgrade|updates|update-panel|update-wings|update-both|uninstall|'') ;;
  *) usage >&2; exit 2 ;;
esac

# shellcheck source=lib/lib.sh
source "$dir/lib/lib.sh"
unset INSTALL_SETTINGS
action="${1:-}"
if [[ -z "$action" ]]; then
  welcome ""
  options=("Fresh Panel (latest stable 2.x)" "Fresh Wings (latest stable 1.x)" "Fresh Panel and Wings (latest stable)" \
    "Check V1 upgrade readiness" "Upgrade Panel $V1_REQUIRED to $MIGRATION_PANEL_VERSION" \
    "Check for updates" "Update Panel" "Update Wings" "Update Panel and Wings" "Uninstall (destructive)" "Quit")
  actions=(panel wings both check upgrade updates update-panel update-wings update-both uninstall quit)
  for index in "${!options[@]}"; do output "[$index] ${options[index]}"; done
  read -rp "* Choose 0-10: " selection
  [[ "$selection" =~ ^([0-9]|10)$ ]] || { error "Invalid selection"; exit 2; }
  action=${actions[selection]}
fi
[[ "$action" != quit ]] || exit 0
command -v flock >/dev/null || { error "Install util-linux first"; exit 1; }
exec 9> /run/automating-pterodactyl.lock
flock -n 9 || { error "Another installer is running."; exit 1; }
case "$action" in
  check|upgrade) bash "$dir/installers/upgrade.sh" "$action" ;;
  updates|update-panel|update-wings|update-both) bash "$dir/installers/update.sh" "$action" ;;
  both)
    # Resolve both before making any changes, even if the Wings install runs later.
    select_fresh_release panel
    panel_release="$fresh_version $fresh_digest"
    output "Selected Panel v$fresh_version"
    select_fresh_release wings
    wings_release="$fresh_version $fresh_digest"
    output "Selected Wings v$fresh_version ($ARCH)"
    INSTALL_SETTINGS=$(mktemp)
    export INSTALL_SETTINGS
    trap 'rm -f "$INSTALL_SETTINGS"' EXIT
    run_ui panel "$panel_release"
    read -rp "* Panel installed. Proceed with Wings? (y/N) " answer
    if is_yes "$answer"; then run_ui wings "$wings_release"; fi
    ;;
  *) run_ui "$action" ;;
esac
