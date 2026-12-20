#!/usr/bin/env bash
# Real release parsing, archive extraction, checksums, backup and filesystem swaps.
# GitHub, PHP, Composer, MariaDB and systemd are isolated fixtures.
set -eo pipefail
source installers/update.sh
source lib/releases.sh
# shellcheck source=/dev/null
source <(sed -n '/^is_yes() {$/,/^}$/p' lib/lib.sh)
scenario=$1
export FIXTURE=${2:?Missing simulation directory}
[[ -d "$FIXTURE" && ! -L "$FIXTURE" && -z "$(ls -A --ignore=log "$FIXTURE")" ]]
INSTALLER_DIR=$PWD
OS=ubuntu
ARCH=amd64
backup_root=$FIXTURE/backups
live=$FIXTURE/panel
site=$FIXTURE/site
enabled=$FIXTURE/enabled
binary=$FIXTURE/bin/wings
config=$FIXTURE/config.yml
old=$FIXTURE/v1
mkdir -p "$live"/{config,vendor,storage} "$FIXTURE"/{bin,release/config,backups,v1}
export PATH="$FIXTURE/bin:$PATH"
touch "$live"/{artisan,vendor/autoload.php}
echo 'APP_KEY=fixture' > "$live/.env"
echo keep > "$live/storage/data"
echo "    'version' => '2.0.9'," > "$live/config/app.php"
echo "    'version' => '2.0.10'," > "$FIXTURE/release/config/app.php"
touch "$FIXTURE/release/composer.lock" "$FIXTURE/release/artisan"
sed 's|<php_socket>|/run/php/php8.3-fpm.sock|' configs/nginx_ssl.conf > "$site"
ln -s "$site" "$enabled"
printf '#!/bin/bash\necho 8.3\n' > "$FIXTURE/bin/php"
printf '#!/bin/bash\necho "wings v1.13.5"\n' > "$binary"
sed 's/1.13.5/1.13.6/' "$binary" > "$FIXTURE/wings"
echo 'original config' > "$config"
cat > "$FIXTURE/bin/curl" <<'STUB'
#!/usr/bin/env bash
set -eu
url=${!#}
echo "$url" >> "$FIXTURE/requests"
case "$url" in
  https://api.github.com/repos/pterodactyl/panel/releases*page=1) cat "$FIXTURE/panel.json" ;;
  https://api.github.com/repos/pterodactyl/wings/releases*page=1) cat "$FIXTURE/wings.json" ;;
  https://api.github.com/repos/pterodactyl/wings/releases*page=2) cat "$FIXTURE/page2" ;;
  https://github.com/pterodactyl/panel/releases/download/v2.0.10/panel.tar.gz) cp "$FIXTURE/panel.tar.gz" "${@: -2:1}" ;;
  https://github.com/pterodactyl/wings/releases/download/v1.13.6/wings_linux_*) cp "$FIXTURE/wings" "${@: -2:1}" ;;
  *) exit 22 ;;
esac
STUB
chmod +x "$FIXTURE/bin/"*
for tool in php curl wings; do
  [[ "$(command -v "$tool")" == "$FIXTURE/bin/$tool" ]] || {
    echo "Cannot run simulated $tool. Check whether the temporary directory allows execution." >&2
    exit 1
  }
done
record() { echo "$*" >> "$FIXTURE/events"; }
output() { echo "$*"; }
success() { echo "$*"; }
warning() { echo "$*"; }
nginx() { :; }
composer() { :; }
runuser() { return 1; }
chown() { :; }
sleep() { :; }
as_web() {
  case "$1" in
    cp|tar) command "$@" ;;
    *) record "$*"; [[ "$scenario" != composer-failure ]] ;;
  esac
}
systemctl() {
  record "$*"
  if [[ "$1" == show ]]; then echo "{ path=$binary ; argv[]=$binary ; }"; fi
  if [[ "$scenario" == wings-failure && "$*" == "start wings" ]]; then return 1; fi
  return 0
}
mariadb() { printf 'local:3306:/db/\n42\n'; }
mariadb-dump() { echo 'CREATE TABLE migrations (id int);'; }
database_identity() { echo 'games local:3306:/db/'; }
artisan() {
  record "$*"
  if [[ "$scenario" == migration-failure && "$2" == migrate ]]; then return 1; fi
  return 0
}
action=update-both
response=Yes
case "$scenario" in
  check-only) action=updates ;;
  double-v)
    sed -i 's/wings v/wings vv/' "$binary" "$FIXTURE/wings"
    echo 'echo "Copyright © 2018 - 2026 Dane Everitt & Contributors"' >> "$binary"
    ;;
  unknown-wings) action=updates; sed -i 's/1.13.5/develop/' "$binary" ;;
  preview-wings) sed -i 's/1.13.5/1.13.5-rc.1/' "$binary" ;;
  cancel) response= ;;
  up-to-date) sed -i 's/2.0.9/2.0.10/' "$live/config/app.php"; cp "$FIXTURE/wings" "$binary" ;;
  newer) sed -i 's/2.0.9/2.1.0/' "$live/config/app.php"; sed -i 's/1.13.5/1.14.0/' "$binary" ;;
  v1) sed -i 's/2.0.9/1.15.3/' "$live/config/app.php" ;;
  beta) sed -i 's/2.0.9/2.0.9-beta.1/' "$live/config/app.php" ;;
  missing) mv "$live" "$FIXTURE/absent"; rm "$binary" ;;
  panel-only) action=update-panel ;;
  wings-only) action=update-wings; ARCH=arm64 ;;
  bad-panel) sed -i 's/2.0.10/2.0.7/' "$FIXTURE/release/config/app.php" ;;
esac
tar -czf "$FIXTURE/panel.tar.gz" -C "$FIXTURE/release" .
pd=$(sha256sum "$FIXTURE/panel.tar.gz" | cut -d' ' -f1)
wd=$(sha256sum "$FIXTURE/wings" | cut -d' ' -f1)
cat > "$FIXTURE/panel.json" <<JSON
[
  {"draft":false,"prerelease":false,"tag_name":"v3.0.0"},
  {"draft":true,"prerelease":false,"tag_name":"v2.9.0"},
  {"draft":false,"prerelease":true,"tag_name":"v2.8.0"},
  {"draft":false,"prerelease":false,"tag_name":"v2.7.0-beta.2"},
  {"draft":false,"prerelease":false,"tag_name":"v2.0.9"},
  {"draft":false,"prerelease":false,"tag_name":"v2.0.10","assets":[{"name":"panel.tar.gz","state":"uploaded","digest":"sha256:$pd"}]}
]
JSON
echo "[{\"draft\":false,\"prerelease\":false,\"tag_name\":\"v1.13.6\",\"assets\":[{\"name\":\"wings_linux_$ARCH\",\"state\":\"uploaded\",\"digest\":\"sha256:$wd\"}]}]" > "$FIXTURE/wings.json"
case "$scenario" in
  bad-digest) echo 'changed' >> "$FIXTURE/wings" ;;
  no-hash) sed -i 's/sha256:/bad:/' "$FIXTURE/wings.json" ;;
  invalid-api) echo '{}' > "$FIXTURE/panel.json" ;;
  pagination)
    mv "$FIXTURE/wings.json" "$FIXTURE/page2"
    python3 -I -c 'import json; print(json.dumps([dict(draft=False, prerelease=True, tag_name="v1.99.0")] * 100))' > "$FIXTURE/wings.json"
    ;;
esac
run_updates "$action" <<< "$response"
