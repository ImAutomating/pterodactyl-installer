#!/usr/bin/env bash
# Isolated process for each scenario. Real files and backup tools, stubbed host services.
set -eo pipefail
source installers/upgrade.sh
source lib/releases.sh
# Load the same confirmation helper without running the host and root checks.
# shellcheck source=/dev/null
source <(sed -n '/^is_yes() {$/,/^}$/p' lib/lib.sh)
scenario=$1
root=$2
INSTALLER_DIR=$PWD
live=$root/panel
old=$root/panel-1.x
site=$root/site
enabled=$root/enabled
backup_root=$root
OS=ubuntu
mkdir -p "$live"/{vendor,config} "$root/bin"
touch "$live/artisan" "$live/vendor/autoload.php"
echo 'APP_KEY=example' > "$live/.env"
echo "    'version' => '1.15.3'," > "$live/config/app.php"
sed '/location \^~ \/assets\//,+4d;s|<php_socket>|/run/php/php8.3-fpm.sock|' configs/nginx_ssl.conf > "$site"
ln -s "$site" "$enabled"
printf '#!/bin/bash\necho 8.3\n' > "$root/bin/php"
chmod +x "$root/bin/php"
PATH="$root/bin:$PATH"

record() { echo "$*" >> "$root/events"; }
output() { echo "$*"; }
success() { echo "$*"; }
warning() { echo "$*"; }
systemctl() { record "$*"; }
nginx() {
  record nginx
  if [[ "$scenario" == nginx ]] && grep -Fq '/assets/' "$site"; then return 1; fi
  return 0
}
composer() { :; }
chown() { :; }
as_web() { record "$*"; [[ "$scenario" != composer ]]; }
mariadb() { printf 'local:3306:/db/\n42\n'; }
mariadb-dump() {
  [[ "$scenario" != dump ]] || return 1
  echo 'CREATE TABLE migrations (id int);'
}
database_identity() {
  [[ "$scenario" != invalid_env ]] || return 1
  echo 'games local:3306:/db/'
}
unpack_panel() { echo 'V2' > artisan; }
artisan() {
  record "$*"
  if [[ "$scenario" == migrate && "$2" == migrate ]]; then return 1; fi
  if [[ "$scenario" == switch && "$2" == optimize:clear ]]; then return 1; fi
  return 0
}
case "$scenario" in
  wrong_version) sed -i 's/1.15.3/1.14.0/' "$live/config/app.php" ;;
  previous) mkdir "$old" ;;
  assets) cp configs/nginx.conf "$site"; sed -i 's|<php_socket>|/run/php/php8.3-fpm.sock|' "$site" ;;
  ambiguous) echo 'location / {' >> "$site" ;;
  cached) mkdir -p "$live/bootstrap/cache"; touch "$live/bootstrap/cache/config.php" ;;
esac
cp "$site" "$root/original"
preflight
case "$scenario" in
  cancel) upgrade <<< 'UPGRADE games' ;;
  negative) upgrade <<< 'no' ;;
  partial) upgrade <<< 'ye' ;;
  accept-*) upgrade <<< "${scenario#accept-}" ;;
  blank) upgrade <<< '' ;;
  padded) upgrade <<< ' YES ' ;;
  *) upgrade <<< 'YES' ;;
esac
