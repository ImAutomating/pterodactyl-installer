#!/usr/bin/env bash
# Run the real menu and settings handoff in a private copy without host changes.
set -eo pipefail
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
cp -r install.sh configs ui lib "$dir"
cd "$dir"
# Use fixture paths and never include any real installer in this copy.
sed -i 's|/run/automating-pterodactyl.lock|./sample.lock|' install.sh
sed -i 's|/var/www/pterodactyl|./existing-panel|g;s|/etc/pterodactyl|./existing-wings|g;s|/usr/local/bin/wings|./existing-bin|g' ui/*.sh
sed -i '/^# Exit with error status code if user is not root/,$d' lib/lib.sh
cat >>lib/lib.sh <<'STUB'
OS=ubuntu
OS_VER=24.04
ARCH=amd64
check_virt() { :; }
run_installer() {
  echo "$1" >> calls
  if [[ "$1" == panel ]]; then
    [[ "$timezone" == Europe/London && "$user_password" == examplePass123 && -n "$MYSQL_PASSWORD" ]] || exit 3
    printf 'CONFIGURE_FIREWALL=false\nCONFIGURE_LETSENCRYPT=false\nASSUME_SSL=false\nFQDN=%s\nEMAIL=%s\nPANEL_MAJOR_VERSION=2\n' \
      "$FQDN" "$email" > "$INSTALL_SETTINGS"
  elif [[ "$1" == wings && -s "$INSTALL_SETTINGS" ]]; then
    [[ "$FQDN" == panel.example.org && "$EMAIL" == contact@example.org ]] || exit 4
  fi
}
STUB
# Five empty/default fields across database, timezone and admin email.
panel_input=$'\n\n\n\ncontact@example.org\n\nsample\nTest\nAdmin\nexamplePass123\npanel.example.org\nn\nn\nn\nn\ny'
bash install.sh <<< 10 > menu.out
mkdir installers
printf '%s\n' 'echo "$1" > chosen' > installers/update.sh
choices=(updates update-panel update-wings update-both)
for i in 0 1 2 3; do
  bash install.sh <<< "$((5+i))" >/dev/null
  [[ "$(cat chosen)" == "${choices[i]}" ]]
done
grep -Fq '[9] Uninstall (destructive)' menu.out
echo 'PASS update menu and two-digit quit'
if bash install.sh <<< '0+1' >/dev/null 2>&1; then exit 1; fi
bash install.sh <<< "0
$panel_input" > panel.out
[[ "$(cat calls)" == panel ]]
if grep -qF examplePass123 panel.out; then exit 1; fi
echo 'PASS fresh Panel prompts and redaction'
: > calls
bash install.sh wings <<< $'n\nn\nn\ny' > wings.out
[[ "$(cat calls)" == wings ]]
echo 'PASS standalone Wings prompts'
: > calls
bash install.sh <<< "2
$panel_input
y
n
y" > combined.out
[[ "$(cat calls)" == $'panel\nwings' ]]
echo 'PASS combined installation settings'
mkdir existing-panel
: > calls
if bash install.sh panel </dev/null > refusal.out 2>&1; then exit 1; fi
grep -q 'existing Panel' refusal.out
[[ ! -s calls ]]
echo 'PASS existing Panel refusal'
