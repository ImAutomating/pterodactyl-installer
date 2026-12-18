#!/usr/bin/env bash
# Sourced in the menu test's private directory. Use actual release selection
# and verification with a local GitHub stand-in and no host changes.
export FIXTURE=$PWD
mkdir bin installers
echo 'Panel archive fixture' > panel.asset
echo 'Wings binary fixture' > wings.asset
pd=$(sha256sum panel.asset | cut -d' ' -f1)
wd=$(sha256sum wings.asset | cut -d' ' -f1)
cat > panel.json <<JSON
[
 {"tag_name":"v2.10.1","draft":false,"prerelease":false,"assets":[{"name":"panel.tar.gz","state":"uploaded","digest":"sha256:$pd"}]},
 {"tag_name":"v2.9.9","draft":false,"prerelease":false},
 {"tag_name":"v2.11.0","draft":true,"prerelease":false},
 {"tag_name":"v2.12.0-rc.1","draft":false,"prerelease":false},
 {"tag_name":"v3.0.0","draft":false,"prerelease":false}
]
JSON
cat > wings.json <<JSON
[
 {"tag_name":"v1.14.3","draft":false,"prerelease":false,"assets":[
   {"name":"wings_linux_amd64","state":"uploaded","digest":"sha256:$wd"},
   {"name":"wings_linux_arm64","state":"uploaded","digest":"sha256:$wd"}]},
 {"tag_name":"v1.15.0","draft":false,"prerelease":true}
]
JSON
cat > bin/curl <<'STUB'
#!/usr/bin/env bash
set -eu
echo "${!#}" >> "$FIXTURE/requests"
case "${!#}" in
  https://api.github.com/repos/pterodactyl/panel/releases*page=1) cat "$FIXTURE/panel.json" ;;
  https://api.github.com/repos/pterodactyl/wings/releases*page=1) cat "$FIXTURE/wings.json" ;;
  https://github.com/pterodactyl/panel/releases/download/v2.10.1/panel.tar.gz) cp "$FIXTURE/panel.asset" "${@: -2:1}" ;;
  https://github.com/pterodactyl/wings/releases/download/v1.14.3/wings_linux_*) cp "$FIXTURE/wings.asset" "${@: -2:1}" ;;
  *) exit 22 ;;
esac
STUB
chmod +x bin/curl
for component in panel wings; do
  cat > "installers/$component.sh" <<'STUB'
source lib/lib.sh
component=$(basename "$0" .sh)
fetch_fresh_asset "$component" "$1"
cmp "$fresh_file" "$component.asset"
echo "$component" >> calls
if [[ "$component" == panel ]]; then
  [[ "$timezone" == Europe/London && "$user_password" == examplePass123 && -n "$MYSQL_PASSWORD" ]] || exit 3
  printf 'CONFIGURE_FIREWALL=false\nCONFIGURE_LETSENCRYPT=false\nASSUME_SSL=false\nFQDN=%s\nEMAIL=%s\nPANEL_MAJOR_VERSION=2\n' \
    "$FQDN" "$email" > "$INSTALL_SETTINGS"
elif [[ -s "$INSTALL_SETTINGS" ]]; then
  [[ "$FQDN" == panel.example.org && "$EMAIL" == contact@example.org ]] || exit 4
fi
STUB
done
