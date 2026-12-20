#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Compatibility entry point for deployed launchers that require /install.sh.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
bash -n "$root/assets/pteroinstaller.sh"
exec bash "$root/assets/pteroinstaller.sh" "$@"
