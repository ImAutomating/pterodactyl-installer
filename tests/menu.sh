#!/usr/bin/env bash
# Run the real menu and settings handoff in a private copy without host changes.
set -eo pipefail
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
cp -R assets configs ui lib "$dir"
fixture=$PWD/tests/fresh-fixture.sh
cd "$dir"
# shellcheck source=tests/fresh-fixture.sh
source "$fixture"
# Use fixture paths and never include any real installer in this copy.
sed -i 's|/run/automating-pterodactyl.lock|./sample.lock|' assets/pteroinstaller.sh
sed -i 's|/var/www/pterodactyl|./existing-panel|g;s|/etc/pterodactyl|./existing-wings|g;s|/usr/local/bin/wings|./existing-bin|g' ui/*.sh
sed -i '/^# Exit with error status code if user is not root/,$d' lib/lib.sh
cat >>lib/lib.sh <<'STUB'
OS=ubuntu
OS_VER=24.04
ARCH=${TEST_ARCH:-amd64}
export PATH="$FIXTURE/bin:$PATH"
check_virt() { :; }
STUB
# Five empty/default fields across database, timezone and admin email.
panel_input=$'\n\n\n\ncontact@example.org\n\nsample\nTest\nAdmin\nexamplePass123\npanel.example.org\nn\nn\nn\nn\ny'
bash assets/pteroinstaller.sh <<< 10 > menu.out
bash assets/pteroinstaller.sh --version > version.out
for view in menu.out version.out; do
  grep -Fq 'V2 modifications © 2026 Automating' "$view"
  grep -Fq 'Original installer © 2018–2026 Vilhelm Prytz and contributors' "$view"
done
echo 'PASS installer credits'
cat > installers/update.sh <<'STUB'
echo "$1" > chosen
STUB
choices=(updates update-panel update-wings update-both)
for i in 0 1 2 3; do
  bash assets/pteroinstaller.sh <<< "$((5+i))" >/dev/null
  [[ "$(cat chosen)" == "${choices[i]}" ]]
done
[[ ! -e requests ]]
grep -Fq '[0] Fresh Panel (latest stable 2.x)' menu.out
grep -Fq '[9] Uninstall (destructive)' menu.out
echo 'PASS update menu and two-digit quit'
if bash assets/pteroinstaller.sh <<< '0+1' >/dev/null 2>&1; then exit 1; fi
bash assets/pteroinstaller.sh <<< "0
$panel_input" > panel.out
[[ "$(cat calls)" == panel ]]
if grep -qF examplePass123 panel.out; then exit 1; fi
grep -Fq 'Selected Panel v2.10.1' panel.out
[[ "$(wc -l < requests)" == 2 ]]
: > requests
echo 'PASS fresh Panel stable version, prompts and redaction'
: > calls
TEST_ARCH=arm64 bash assets/pteroinstaller.sh wings <<< $'n\nn\nn\ny' > wings.out
[[ "$(cat calls)" == wings ]]
grep -Fq 'Selected Wings v1.14.3 (arm64)' wings.out
grep -q 'wings_linux_arm64' requests
[[ "$(wc -l < requests)" == 2 ]]
: > requests
echo 'PASS standalone Wings stable version and ARM64'
: > calls
bash assets/pteroinstaller.sh <<< "2
$panel_input
y
n
y" > combined.out
[[ "$(cat calls)" == $'panel\nwings' ]]
[[ "$(wc -l < requests)" == 4 ]]
grep -q 'wings_linux_amd64' requests
[[ "$(sed -n '2p' requests)" == *"api.github.com/repos/pterodactyl/wings"* ]]
echo 'PASS combined lookup before installation and no repeated requests'
: > calls
: > requests
echo '[]' > wings.json
if bash assets/pteroinstaller.sh both <<< "$panel_input" > combined-failure.out 2>&1; then exit 1; fi
grep -q 'no stable 1.x' combined-failure.out
[[ ! -s calls && "$(wc -l < requests)" == 2 ]]
echo 'PASS combined lookup failure stops before either install'
echo 'corrupt' > panel.asset
if bash assets/pteroinstaller.sh panel <<< "$panel_input" > digest.out 2>&1; then exit 1; fi
grep -q 'verification failed' digest.out
[[ ! -s calls ]]
echo 'PASS fresh Panel digest failure'
mkdir existing-panel
: > calls
if bash assets/pteroinstaller.sh panel </dev/null > refusal.out 2>&1; then exit 1; fi
grep -q 'existing Panel' refusal.out
[[ ! -s calls ]]
echo 'PASS existing Panel refusal'
