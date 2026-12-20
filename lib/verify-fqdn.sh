#!/bin/bash

set -eo pipefail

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

# Modified by Automating, 2026-12-18. Use this distribution only.
# shellcheck source=lib/lib.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)/lib/lib.sh"

valid_hostname "$1"
addresses=$(getent ahosts "$1" | awk '!seen[$1]++ {print $1}') || {
  error "Cannot resolve $1 using this machine's resolver."
  exit 1
}
[[ -n "$addresses" ]] || exit 1
output "Local DNS results for $1"
printf '%s\n' "$addresses"
output "Check all A and AAAA records, NAT and proxy settings. DNS alone cannot verify HTTP reachability."
read -rp "* Does this hostname point to the intended server? (y/N) " answer
is_yes "$answer"
