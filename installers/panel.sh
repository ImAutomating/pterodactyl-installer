#!/bin/bash

set -e -o pipefail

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

# ------------------ Variables ----------------- #

# Domain name / IP
FQDN="${FQDN:-localhost}"

# Default MySQL credentials
MYSQL_DB="${MYSQL_DB:-panel}"
MYSQL_USER="${MYSQL_USER:-pterodactyl}"
MYSQL_PASSWORD="${MYSQL_PASSWORD:-$(gen_passwd 64)}"

# Environment
timezone="${timezone:-Europe/London}"
telemetry="${telemetry:-true}"

# Assume SSL, will fetch different config if true
ASSUME_SSL="${ASSUME_SSL:-false}"
CONFIGURE_LETSENCRYPT="${CONFIGURE_LETSENCRYPT:-false}"

# Firewall
CONFIGURE_FIREWALL="${CONFIGURE_FIREWALL:-false}"

# Must be assigned to work, no default values
email="${email:-}"
user_email="${user_email:-}"
user_username="${user_username:-}"
user_firstname="${user_firstname:-}"
user_lastname="${user_lastname:-}"
user_password="${user_password:-}"

missing=()

for var in email user_email user_username user_firstname user_lastname user_password; do
  if [[ -z "${!var}" ]]; then
    missing+=("$var")
  fi
done

if (( ${#missing[@]} > 0 )); then
  for m in "${missing[@]}"; do
    error "${m} is required"
  done
  exit 1
fi

export -n user_password MYSQL_PASSWORD
valid_database_identifier "$MYSQL_DB"
valid_database_identifier "$MYSQL_USER"
valid_panel_database_password "$MYSQL_PASSWORD"
valid_admin_username "$user_username"
valid_admin_name "$user_firstname"
valid_admin_name "$user_lastname"
valid_admin_password "$user_password"
valid_hostname "$FQDN"
if [ -d /var/www/pterodactyl ]; then
  error "An existing Panel installation was detected. This script only supports fresh installations."
  output "Upgrade guide: https://docs.pterodactyl.io/v2/upgrading/upgrading-from-v1"
  exit 1
fi

# --------- Main installation functions -------- #

install_composer() {
  output "Installing composer.."
  local expected setup
  setup=$(mktemp)
  expected=$(curl -fsS https://composer.github.io/installer.sig)
  curl -fsS https://getcomposer.org/installer -o "$setup"
  [[ "$expected" =~ ^[0-9a-f]{96}$ ]]
  printf '%s  %s\n' "$expected" "$setup" | sha384sum -c -
  "$PHP_BIN" "$setup" --2 --install-dir=/usr/local/bin --filename=composer
  rm -f "$setup"
  success "Composer installed!"
}

ptdl_dl() {
  output "Extracting verified Panel files..."
  mkdir -p /var/www
  mkdir /var/www/pterodactyl
  cd /var/www/pterodactyl || exit
  extract_panel "$fresh_file"
  chmod -R 755 storage/* bootstrap/cache/

  install -m 0600 .env.example .env

  success "Downloaded pterodactyl panel files!"
}

install_composer_deps() {
  output "Installing composer dependencies.."
  export COMPOSER_ALLOW_SUPERUSER=1
  "$PHP_BIN" /usr/local/bin/composer install --no-dev --optimize-autoloader
  "$PHP_BIN" /usr/local/bin/composer check-platform-reqs --no-dev
  success "Installed composer dependencies!"
}

# Pass secrets via stdin so they never appear in the OS process list.
artisan_with_password() {
  local secret=$1
  shift
  # shellcheck disable=SC2016
  printf '%s' "$secret" | "$PHP_BIN" -r '
    $_SERVER["argv"][] = "--password=" . stream_get_contents(STDIN);
    require "artisan";
  ' -- "$@" --no-interaction
}

# Configure environment
configure() {
  output "Configuring environment.."

  local app_url="http://$FQDN"
  [ "$ASSUME_SSL" == true ] && app_url="https://$FQDN"
  [ "$CONFIGURE_LETSENCRYPT" == true ] && app_url="https://$FQDN"

  # Generate encryption key
  "$PHP_BIN" artisan key:generate --force

  # Fill in environment:setup automatically
  "$PHP_BIN" artisan p:environment:setup \
    --author="$email" \
    --url="$app_url" \
    --timezone="$timezone" \
    --cache="redis" \
    --session="redis" \
    --queue="redis" \
    --redis-host="localhost" \
    --redis-pass="null" \
    --redis-port="6379" \
    --telemetry="$telemetry" \
    --settings-ui=true

  # Fill in environment:database credentials automatically
  artisan_with_password "$MYSQL_PASSWORD" p:environment:database \
    --host="127.0.0.1" \
    --port="3306" \
    --database="$MYSQL_DB" \
    --username="$MYSQL_USER"

  # configures database
  "$PHP_BIN" artisan migrate --seed --force

  # Create user account
  artisan_with_password "$user_password" p:user:make \
    --email="$user_email" \
    --username="$user_username" \
    --name-first="$user_firstname" \
    --name-last="$user_lastname" \
    --admin=1

  success "Configured environment!"
}

# set the correct folder permissions depending on OS and webserver
set_folder_permissions() {
  # if os is ubuntu or debian, we do this
  case "$OS" in
  debian | ubuntu)
    chown -R www-data:www-data .
    ;;
  rocky | almalinux)
    chown -R nginx:nginx .
    ;;
  esac
}

insert_cronjob() {
  output "Installing cronjob.. "

  {
    crontab -l 2>/dev/null || true
    echo "* * * * * $PHP_BIN /var/www/pterodactyl/artisan schedule:run >> /dev/null 2>&1"
  } | crontab -
  case "$OS" in
  ubuntu | debian)
    systemctl enable --now cron
    ;;
  rocky | almalinux)
    systemctl enable --now crond
    ;;
  esac

  success "Cronjob installed!"
}

install_pteroq() {
  output "Installing pteroq service.."

  install -m 0644 "$INSTALLER_DIR/configs/pteroq.service" /etc/systemd/system/pteroq.service
  sed -i -e "s@redis-server.service@${CACHE_SERVICE}.service@g" -e "s@/usr/bin/php @$PHP_BIN @g" /etc/systemd/system/pteroq.service

  case "$OS" in
  debian | ubuntu)
    sed -i -e "s@<user>@www-data@g" /etc/systemd/system/pteroq.service
    ;;
  rocky | almalinux)
    sed -i -e "s@<user>@nginx@g" /etc/systemd/system/pteroq.service
    ;;
  esac

  systemctl daemon-reload
  systemctl enable pteroq.service
  systemctl start pteroq

  success "Installed pteroq!"
}

# -------- OS specific install functions ------- #

enable_services() {
  systemctl enable --now "$CACHE_SERVICE"
  case "$OS" in
  ubuntu | debian)
    systemctl enable --now php8.3-fpm
    ;;
  esac
  systemctl enable nginx
  systemctl enable mariadb
  systemctl start mariadb
}

selinux_allow() {
  setsebool -P httpd_can_network_connect 1 || true # these commands can fail OK
  setsebool -P httpd_execmem 1 || true
  setsebool -P httpd_unified 1 || true
}

php_fpm_conf() {
  install -m 0644 "$INSTALLER_DIR/configs/www-pterodactyl.conf" /etc/php-fpm.d/www-pterodactyl.conf

  systemctl enable php-fpm
  systemctl start php-fpm
}

ubuntu_dep() {
  # Install deps for adding repos
  install_packages "software-properties-common apt-transport-https ca-certificates gnupg"

  # Add Ubuntu universe repo
  add-apt-repository universe -y
  case "$OS_VER_MAJOR" in
  22 | 26)
    LC_ALL=C.UTF-8 add-apt-repository -y ppa:ondrej/php
    ;;
  esac
}

debian_dep() {
  # Install deps for adding repos
  install_packages "dirmngr ca-certificates apt-transport-https lsb-release gnupg"

  # Install PHP 8.3 using sury's repo
  mkdir -p /etc/apt/keyrings
  curl -fsSL https://packages.sury.org/php/apt.gpg | gpg --dearmor --yes -o /etc/apt/keyrings/php.gpg
  echo "deb [signed-by=/etc/apt/keyrings/php.gpg] https://packages.sury.org/php/ $(lsb_release -sc) main" | tee /etc/apt/sources.list.d/php.list
}

alma_rocky_dep() {
  # SELinux tools
  install_packages "policycoreutils selinux-policy selinux-policy-targeted epel-release"

  # add remi repo (php8.3)
  if [ "$OS_VER_MAJOR" != "10" ]; then
    install_packages "https://rpms.remirepo.net/enterprise/remi-release-$OS_VER_MAJOR.rpm"
    dnf module enable -y php:remi-8.3
    if ! command -v mariadbd >/dev/null 2>&1; then
      dnf module enable -y mariadb:10.11
    fi
  fi
}

dep_install() {
  output "Installing dependencies for $OS $OS_VER..."

  # Update repos before installing
  update_repos

  if [[ "$CONFIGURE_FIREWALL" == true ]]; then
    install_firewall
    firewall_ports
  fi

  case "$OS" in
  ubuntu | debian)
    if [ "$OS" == "ubuntu" ]; then
      ubuntu_dep
      if [ "$OS_VER_MAJOR" == "22" ] && ! command -v mariadbd >/dev/null 2>&1; then
        curl -fsSL "$MARIADB_URL" | bash -s -- --mariadb-server-version=mariadb-10.11 --skip-maxscale --skip-tools
      fi
    else
      debian_dep
    fi

    update_repos

    # Install dependencies
    install_packages "php8.3 php8.3-{cli,common,gd,mysql,mbstring,bcmath,xml,fpm,curl,zip,intl} \
      mariadb-common mariadb-server mariadb-client \
      nginx \
      redis-server \
      zip unzip tar \
      git cron"

    [ "$CONFIGURE_LETSENCRYPT" == true ] && install_packages "certbot python3-certbot-nginx"

    ;;
  rocky | almalinux)
    alma_rocky_dep

    # Install dependencies
    install_packages "php php-{common,fpm,cli,mysqlnd,gd,mbstring,pdo,zip,bcmath,xml,opcache,process,sodium,intl} \
      mariadb mariadb-server \
      nginx \
      $CACHE_SERVICE \
      zip unzip tar \
      git cronie"

    [ "$CONFIGURE_LETSENCRYPT" == true ] && install_packages "certbot python3-certbot-nginx"

    # Allow nginx
    selinux_allow

    # Create config for php fpm
    php_fpm_conf
    ;;
  esac

  enable_services

  success "Dependencies installed!"
}

# --------------- Other functions -------------- #

firewall_ports() {
  output "Opening ports: 22 (SSH), 80 (HTTP) and 443 (HTTPS)"

  firewall_allow_ports "22 80 443"

  success "Firewall ports opened!"
}

letsencrypt() {
  FAILED=false

  output "Configuring Let's Encrypt..."

  # Obtain certificate
  certbot --nginx --redirect --no-eff-email --email "$email" -d "$FQDN" || FAILED=true

  # Check if it succeded
  if [ ! -d "/etc/letsencrypt/live/$FQDN/" ] || [ "$FAILED" == true ]; then
    warning "The process of obtaining a Let's Encrypt certificate failed!"
    echo -n "* Still assume SSL? (y/N): "
    read -r CONFIGURE_SSL

    if is_yes "$CONFIGURE_SSL"; then
      ASSUME_SSL=true
      CONFIGURE_LETSENCRYPT=false
      configure_nginx
    else
      ASSUME_SSL=false
      CONFIGURE_LETSENCRYPT=false
      sed -i "s@^APP_URL=.*@APP_URL=http://$FQDN@" .env
      "$PHP_BIN" artisan config:clear
      "$PHP_BIN" artisan queue:restart
      configure_nginx
    fi
  else
    success "The process of obtaining a Let's Encrypt certificate succeeded!"
  fi
}

# ------ Webserver configuration functions ----- #

configure_nginx() {
  output "Configuring nginx .."

  if [ "$ASSUME_SSL" == true ] && [ "$CONFIGURE_LETSENCRYPT" == false ]; then
    DL_FILE="nginx_ssl.conf"
  else
    DL_FILE="nginx.conf"
  fi

  case "$OS" in
  ubuntu | debian)
    PHP_SOCKET="/run/php/php8.3-fpm.sock"
    CONFIG_PATH_AVAIL="/etc/nginx/sites-available"
    CONFIG_PATH_ENABL="/etc/nginx/sites-enabled"
    ;;
  rocky | almalinux)
    PHP_SOCKET="/var/run/php-fpm/pterodactyl.sock"
    CONFIG_PATH_AVAIL="/etc/nginx/conf.d"
    CONFIG_PATH_ENABL="$CONFIG_PATH_AVAIL"
    ;;
  esac

  if [[ -L "$CONFIG_PATH_ENABL/default" ]]; then unlink "$CONFIG_PATH_ENABL/default"; fi

  install -m 0644 "$INSTALLER_DIR/configs/$DL_FILE" "$CONFIG_PATH_AVAIL/pterodactyl.conf"

  sed -i -e "s@<domain>@${FQDN}@g" "$CONFIG_PATH_AVAIL"/pterodactyl.conf

  sed -i -e "s@<php_socket>@${PHP_SOCKET}@g" "$CONFIG_PATH_AVAIL"/pterodactyl.conf
  case "$OS" in
  ubuntu | debian)
    ln -sf "$CONFIG_PATH_AVAIL"/pterodactyl.conf "$CONFIG_PATH_ENABL"/pterodactyl.conf
    ;;
  esac

  if [ "$ASSUME_SSL" == false ] && [ "$CONFIGURE_LETSENCRYPT" == false ]; then
    nginx -t
    systemctl restart nginx
  fi

  success "Nginx configured!"
}

# --------------- Main functions --------------- #

perform_install() {
  output "Starting installation.. this might take a while!"
  dep_install
  check_database_connection
  install_composer
  ptdl_dl
  install_composer_deps
  create_db_user "$MYSQL_USER" "$MYSQL_PASSWORD"
  create_db "$MYSQL_DB" "$MYSQL_USER"
  configure
  set_folder_permissions
  insert_cronjob
  install_pteroq
  configure_nginx
  [ "$CONFIGURE_LETSENCRYPT" == true ] && letsencrypt

  if [ -n "${INSTALL_SETTINGS:-}" ]; then
    check_install_settings
    printf 'CONFIGURE_FIREWALL=%s\nCONFIGURE_LETSENCRYPT=%s\nASSUME_SSL=%s\nFQDN=%s\nEMAIL=%s\nPANEL_MAJOR_VERSION=%s\n' \
      "$CONFIGURE_FIREWALL" "$CONFIGURE_LETSENCRYPT" "$ASSUME_SSL" "$FQDN" "$email" "$PANEL_MAJOR_VERSION" >"$INSTALL_SETTINGS"
  fi

  return 0
}

# ------------------- Install ------------------ #

fetch_fresh_asset panel "${1:-}"
perform_install
