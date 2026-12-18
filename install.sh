#!/bin/bash

set -e -o pipefail

######################################################################################
#                                                                                    #
# Project 'pterodactyl-installer'                                                    #
#                                                                                    #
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

# Modified by ImAutomating, 2026-12-18. No remote installer modules.
dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
# shellcheck source=lib/releases.sh
source "$dir/lib/releases.sh"
usage() {
  echo "Automating $SCRIPT_RELEASE  |  https://automating.pw/pterodactyl.sh"
  echo "Unofficial installer for Panel $PTERODACTYL_PANEL_VERSION and Wings $PTERODACTYL_WINGS_VERSION"
  echo "Usage: bash pterodactyl.sh [panel|wings|both|check|upgrade|updates|update-panel|update-wings|update-both|uninstall|--version|--help]"
  echo "Run without arguments for a menu. Check inspects a native V1 install without upgrading."
}
[[ $# -le 1 ]] || { usage; exit 2; }
case "${1:-}" in
  --help|-h|--version) usage; exit 0 ;;
  panel|wings|both|check|upgrade|updates|update-panel|update-wings|update-both|uninstall|'') ;;
  *) usage >&2; exit 2 ;;
esac

# shellcheck source=lib/lib.sh
source "$dir/lib/lib.sh"
unset INSTALL_SETTINGS
action="${1:-}"
if [[ -z "$action" ]]; then
  welcome ""
  options=("Fresh Panel $PTERODACTYL_PANEL_VERSION" "Fresh Wings $PTERODACTYL_WINGS_VERSION" "Fresh Panel and Wings" \
    "Check V1 upgrade readiness" "Upgrade Panel $V1_REQUIRED to $PTERODACTYL_PANEL_VERSION" \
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
    INSTALL_SETTINGS=$(mktemp)
    export INSTALL_SETTINGS
    trap 'rm -f "$INSTALL_SETTINGS"' EXIT
    run_ui panel
    read -rp "* Panel installed. Proceed with Wings? (y/N) " answer
    if is_yes "$answer"; then run_ui wings; fi
    ;;
  *) run_ui "$action" ;;
esac
