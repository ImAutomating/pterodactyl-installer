#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Local packaging only. No push, tag or deployment.
set -euo pipefail
cd "$(dirname "$0")/.."
bash tests/run.sh
echo "Ready for VM testing. The cPanel files are in dist/."
cat dist/pterodactyl.sh.sha256
