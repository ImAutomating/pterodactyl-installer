#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Automating
# Automating, 2026-12-18. Native installations only.
set -eo pipefail

die() { printf 'Upgrade stopped. %s\n' "$*" >&2; exit 1; }

# Only adapt the stock NGINX layout. Do not guess which of multiple sites to edit.
render_site() {
  awk '
    /^[[:space:]]*root[[:space:]]+\/var\/www\/pterodactyl\/public;/ { roots++ }
    /^[[:space:]]*location.*\/assets/ { conflict++ }
    /^[[:space:]]*location[[:space:]]+\/[[:space:]]*\{/ {
      routes++
      if (roots != 1) exit 1
      print "    location ^~ /assets/ {"
      print "        location ~ /\\. { deny all; }"
      print "        try_files $uri =404;"
      print "    }\n"
    }
    { print }
    END { if (roots != 1 || routes != 1 || conflict) exit 1 }
  ' "$1"
}

as_web() {
  runuser -u www-data -- env -i PATH="$PATH" HOME=/var/www "$@"
}

artisan() {
  (cd "$1" && shift && as_web "$php" artisan "$@")
}

# Never source .env as shell code or pass a DB password on the command line.
# Resolve the effective schema as the web user and compare with the admin connection.
database_identity() {
  # shellcheck disable=SC2016
  (cd "$1" && as_web "$php" -r '
    require "vendor/autoload.php";
    $env = Dotenv\Dotenv::createArrayBacked(getcwd())->load();
    foreach (["DB_URL","DATABASE_URL","DB_SOCKET","DB_PREFIX","APP_CONFIG_CACHE"] as $k)
        if (!empty($env[$k])) exit(1);
    if (($env["DB_CONNECTION"] ?? "mysql") !== "mysql"
        || !in_array($env["DB_HOST"] ?? "", ["localhost","127.0.0.1"], true)
        || ($env["DB_PORT"] ?? "3306") !== "3306"
        || !preg_match("/^[a-zA-Z0-9_]{1,64}$/D", $env["DB_DATABASE"] ?? "")
        || !preg_match("~^base64:[A-Za-z0-9+/]{43}=$~D", $env["APP_KEY"] ?? "")) exit(1);
    $dsn = "mysql:host=".$env["DB_HOST"].";port=3306;dbname=".$env["DB_DATABASE"];
    $pdo = new PDO($dsn, $env["DB_USERNAME"], $env["DB_PASSWORD"] ?? "");
    echo $env["DB_DATABASE"], " ", $pdo->query("SELECT CONCAT(@@hostname, CHAR(58), @@port, CHAR(58), @@datadir)")->fetchColumn();
  ' 2>/dev/null)
}

panel_version() {
  sed -nE "s/^[[:space:]]*'version'[[:space:]]*=>[[:space:]]*'([^']+)'.*/\\1/p" "$1/config/app.php"
}

preflight() {
  local mode=${1:-upgrade}
  [[ "$OS" == ubuntu || "$OS" == debian ]] || die "Native Ubuntu or Debian required."
  [[ -d "$live" && ! -L "$live" && -f "$live/artisan" && -f "$live/.env" && ! -L "$live/.env" &&
     -f "$live/vendor/autoload.php" && ! -e "$live/bootstrap/cache/config.php" ]] ||
    die "Expected stock Panel files, a regular .env and no cached configuration in $live."
  [[ ! -e "$live/storage/framework/down" && ! -e "$live/storage/framework/maintenance.php" ]] || die "The Panel is already offline."
  local version tool service admin
  version=$(panel_version "$live")
  if [[ "$mode" == update ]]; then
    [[ "$version" == "${panel_current:?Missing detected Panel version}" && "$version" == 2.* ]] || die "Panel version changed or is outside 2.x."
  else
    [[ ! -e "$old" && ! -L "$old" ]] || die "Preserve and review $old before retrying."
    [[ "$version" == "$V1_REQUIRED" ]] || die "Found ${version:-unknown}. Update to official V1 $V1_REQUIRED first."
  fi
  for tool in php composer nginx systemctl runuser mariadb mariadb-dump curl sha256sum tar gzip; do
    command -v "$tool" >/dev/null || die "Missing $tool."
  done
  php=$(command -v php)
  php_version=$("$php" -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')
  [[ "$php_version" == 8.3 || "$php_version" == 8.4 ]] || die "Select PHP 8.3 or 8.4 first."
  # shellcheck disable=SC2016
  "$php" -r 'foreach (["intl","pdo_mysql","mbstring","zip","curl","gd","bcmath","dom"] as $e)
    if (!extension_loaded($e)) {fwrite(STDERR, "Missing PHP extension $e\n"); exit(1);}' ||
    die "Install the missing extension for PHP $php_version before upgrading."
  fpm="php$php_version-fpm"
  for service in nginx "$fpm" pteroq; do
    systemctl is-active --quiet "$service" || die "Expected $service to be running."
  done
  [[ -f "$site" && ! -L "$site" && -L "$enabled" && "$site" -ef "$enabled" ]] ||
    die "No matching enabled NGINX site at $site."
  grep -Fq "unix:/run/php/$fpm.sock;" "$site" || die "Check the PHP-FPM socket and CLI version."
  if [[ "$mode" == update ]]; then
    grep -Eq '^[[:space:]]*location[[:space:]]+\^~[[:space:]]+/assets/' "$site" ||
      die "Verify the V2 NGINX assets route first."
  else
    render_site "$site" >/dev/null || die "Custom or pre-existing assets route. Review the NGINX site manually."
  fi
  nginx -t
  identity=$(database_identity "$live") || die "Check Panel .env, APP_KEY and local, unprefixed MySQL connection."
  db=${identity%% *}
  [[ "$db" =~ ^[a-zA-Z0-9_]{1,64}$ ]] || die "Unsupported database name."
  admin=$(mariadb --protocol=socket -u root -N -B "$db" -e \
    'SELECT CONCAT(@@hostname, CHAR(58), @@port, CHAR(58), @@datadir); SELECT COUNT(*) FROM migrations;') ||
    die "Local root access to the Panel database is required."
  [[ "$identity" == "$db ${admin%%$'\n'*}" && "${admin##*$'\n'}" =~ ^[1-9][0-9]*$ ]] ||
    die "The backup and application connections do not match or there are no migrations."
  output "Panel $version at $live | PHP $php_version | local database $db | target ${panel_target:-$MIGRATION_PANEL_VERSION}"
  df -h "$live" "$backup_root"
}

snapshot_panel() {
  phase=backup
  artisan "$live" down
  systemctl stop pteroq
  install -m 0600 "$live/.env" "$backup/panel.env"
  mariadb-dump --protocol=socket -u root --single-transaction --routines --triggers "$db" > "$backup/panel.sql"
  grep -q '^CREATE TABLE .*migrations' "$backup/panel.sql" || die "Invalid database dump."
  tar -czf "$backup/panel.tar.gz" -C "$live" .
  tar -tzf "$backup/panel.tar.gz" >/dev/null
  (cd "$backup" && sha256sum panel.env panel.sql panel.tar.gz nginx.conf > SHA256SUMS && sha256sum -c SHA256SUMS)
}

on_exit() {
  local status=$?
  trap - EXIT
  if (( status != 0 )); then
    set +e
    echo "Stopped during $phase. Working directory $stage. Backup directory $backup." >&2
    if [[ "$phase" == backup ]]; then
      if [[ "$site_changed" == yes ]]; then
        cp -p "$backup/nginx.conf" "$site" && nginx -t && systemctl reload nginx ||
          echo "Check NGINX manually." >&2
      fi
      artisan "$live" up && systemctl start pteroq || echo "Check the Panel and pteroq manually." >&2
    elif [[ "$phase" == migration || "$phase" == switch ]]; then
      systemctl stop pteroq
      echo "Database changes may have started. Keep the Panel offline. Follow RECOVERY.md in $backup before serving traffic." >&2
    fi
  fi
  exit "$status"
}

upgrade() {
  warning "Panel downtime and database changes ahead. Check billing, themes and add-ons, test a clone and take an independent snapshot first."
  output "Wings, server files and the application key will be left in place. No automatic database rollback."
  local confirm
  if ! IFS= read -rp "Continue with the Panel upgrade? (yes/y or Enter to cancel) " confirm || ! is_yes "$confirm"; then
    die "Cancelled without upgrading."
  fi

  backup=$(mktemp -d "$backup_root/automating-v1.XXXXXXXX")
  stage=$(mktemp -d "${live%/*}/.automating-v2.XXXXXXXX")
  phase=staging
  site_changed=no
  trap on_exit EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM HUP
  output "Private backups in $backup. Staging V2 in $stage."
  cp "$INSTALLER_DIR/docs/RECOVERY.md" "$backup/RECOVERY.md"
  printf '%s\n' "$db" > "$backup/database-name"
  cp -p "$site" "$backup/nginx.conf"
  render_site "$site" > "$backup/nginx-v2.conf"
  (cd "$stage" && unpack_panel)
  install -m 0600 "$live/.env" "$stage/.env"
  chown -R www-data:www-data "$stage"
  (
    cd "$stage"
    as_web env COMPOSER_HOME="$stage/.composer" "$php" "$(command -v composer)" install --no-dev --no-interaction --optimize-autoloader
    as_web "$php" "$(command -v composer)" check-platform-reqs --no-dev
  )
  [[ "$(database_identity "$stage")" == "$identity" ]] || die "Staged database identity changed."
  cmp -s "$live/.env" "$stage/.env" || die "Environment changed during staging."
  cmp -s "$site" "$backup/nginx.conf" || die "NGINX site changed during staging."

  snapshot_panel
  cmp -s "$backup/panel.env" "$stage/.env" || die "Environment changed during backup."
  site_changed=yes
  install -m 0644 "$backup/nginx-v2.conf" "$site"
  nginx -t
  artisan "$stage" down

  phase=migration
  artisan "$stage" migrate --force --no-interaction
  cmp -s "$backup/panel.env" "$stage/.env" || die "Environment changed during migration."
  phase=switch
  mv -T "$live" "$old"
  mv -T "$stage" "$live"
  chmod 0755 "$live"
  systemctl reload nginx
  artisan "$live" optimize:clear
  systemctl restart "$fpm"
  systemctl start pteroq
  systemctl is-active --quiet pteroq
  artisan "$live" up
  phase=complete
  success "Panel upgraded. Verify login, nodes, schedules, billing and egg tags. Retain $old and $backup."
}

panel_paths() {
  live=/var/www/pterodactyl
  old=/var/www/pterodactyl-1.x
  site=/etc/nginx/sites-available/pterodactyl.conf
  enabled=/etc/nginx/sites-enabled/pterodactyl.conf
  backup_root=/root
}

main() {
  # shellcheck source=lib/lib.sh
  source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)/lib/lib.sh"
  panel_paths
  preflight
  case "${1:-}" in
    check) success "Preflight passed. Check disk space, integrations and snapshot recovery separately." ;;
    upgrade) upgrade ;;
    *) die "Use check or upgrade." ;;
  esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then main "$@"; fi
