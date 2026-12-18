#!/bin/bash

set -e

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

# ------------------ Variables ----------------- #

# Modified by Automating, 2026-12-18. Scripts and templates travel together.
INSTALLER_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
# shellcheck source=lib/releases.sh
source "$INSTALLER_DIR/lib/releases.sh"

# Path (export everything that is possible, doesn't matter that it exists already)
export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

# OS
export OS=""
export OS_VER_MAJOR=""
export CPU_ARCHITECTURE=""
export ARCH=""
export SUPPORTED=false

# download URLs
export MARIADB_URL="https://downloads.mariadb.com/MariaDB/mariadb_repo_setup"
# Colors
COLOR_YELLOW=$'\033[1;33m'
COLOR_GREEN=$'\033[0;32m'
COLOR_RED=$'\033[0;31m'
COLOR_NC=$'\033[0m'

# email input validation regex
email_regex="^[A-Za-z0-9_+-]+(\.[A-Za-z0-9_+-]+)*@([A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)+[A-Za-z]{2,63}$"

# Charset used to generate random passwords
password_charset='A-Za-z0-9'


# --------------------- Lib -------------------- #

# -------------- Visual functions -------------- #

output() {
  printf '* %s\n' "$1"
}

success() {
  echo ""
  output "${COLOR_GREEN}SUCCESS${COLOR_NC}: $1"
  echo ""
}

error() {
  echo ""
  printf '* %sERROR%s: %s\n' "$COLOR_RED" "$COLOR_NC" "$1" 1>&2
  echo ""
}

warning() {
  echo ""
  output "${COLOR_YELLOW}WARNING${COLOR_NC}: $1"
  echo ""
}

print_brake() {
  for ((n = 0; n < $1; n++)); do
    echo -n "#"
  done
  echo ""
}

print_list() {
  print_brake 30
  for word in $1; do
    output "$word"
  done
  print_brake 30
  echo ""
}

hyperlink() {
  echo -e "\e]8;;${1}\a${1}\e]8;;\a"
}

# First argument is wings / panel / neither
welcome() {

  print_brake 70
  output "Automating | Unofficial Pterodactyl installer $SCRIPT_RELEASE"
  output ""
  output "$AUTOMATING_CREDIT"
  output "$ORIGINAL_CREDIT"
  output "GPL v3 or later | No warranty"
  output "https://automating.pw  |  github.com/ImAutomating/pterodactyl-installer"
  output ""
  output "This script is not associated with the official Pterodactyl Project."
  output ""
  output "Running $OS version $OS_VER."
  if [ "$1" == "panel" ]; then
    output "Selected Panel v$fresh_version"
  elif [ "$1" == "wings" ]; then
    output "Selected Wings v$fresh_version ($ARCH)"
  fi
  print_brake 70
}

# ---------------- Lib functions --------------- #

run_installer() {
  bash -eo pipefail "$INSTALLER_DIR/installers/$1.sh" "${@:2}"
}

run_ui() {
  bash -eo pipefail "$INSTALLER_DIR/ui/$1.sh" "${@:2}"
}

array_contains_element() {
  local e match="$1"
  shift
  for e; do [[ "$e" == "$match" ]] && return 0; done
  return 1
}

valid_email() {
  local local_part="${1%@*}"
  [[ ${#1} -le 191 && ${#local_part} -le 64 && "$1" =~ ${email_regex} ]]
}

is_ip_address() {
  local address="$1"
  if [[ "$address" == '['* || "$address" == *']' ]]; then
    [[ "$address" == '['*']' && "$address" == *:* ]] || return 1
    address="${address#[}"
    address="${address%]}"
  fi
  local part
  local parts
  local count=0
  if [[ "$address" == *:* ]]; then
    if [[ "$address" == *.* ]]; then
      is_ip_address "${address##*:}" || return 1
      address="${address%:*}:0:0"
    fi
    [[ "$address" != *[!0-9a-fA-F:]* && "$address" != *:::* ]] || return 1
    [[ "$address" != :* || "$address" == ::* ]] || return 1
    [[ "$address" != *: || "$address" == *:: ]] || return 1
    if [[ "$address" == *::* ]]; then
      [[ "${address#*::}" != *::* ]] || return 1
    fi
    IFS=: read -r -a parts <<<"$address"
    for part in "${parts[@]}"; do
      [ -z "$part" ] && continue
      [ "${#part}" -le 4 ] || return 1
      count=$((count + 1))
    done
    [[ "$address" == *::* && "$count" -lt 8 || "$count" == 8 && "$address" != *::* ]]
  else
    [[ "$address" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] || return 1
    IFS=. read -r -a parts <<<"$address"
    for part in "${parts[@]}"; do
      [[ "$part" == 0 || "$part" != 0* ]] || return 1
      (( 10#$part <= 255 )) || return 1
    done
  fi
}

valid_hostname() {
  if is_ip_address "$1"; then
    return 0
  fi
  [[ ${#1} -le 253 && ! "$1" =~ ^[0-9.]+$ && "$1" =~ ^([a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)*[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.?$ ]] || {
    error "Enter a valid hostname or IP address."
    return 1
  }
}

check_install_settings() {
  [ -f "$INSTALL_SETTINGS" ] && [ ! -L "$INSTALL_SETTINGS" ] && [ -O "$INSTALL_SETTINGS" ] &&
    [[ "$(stat -c %a "$INSTALL_SETTINGS")" =~ ^[46]00$ ]] &&
    [ "$(stat -c %s "$INSTALL_SETTINGS")" -le 4096 ] || {
    error "INSTALL_SETTINGS must be a regular file owned by root with mode 400 or 600 (maximum 4096 bytes)."
    return 1
  }
}

load_install_settings() {
  check_install_settings || return 1
  if LC_ALL=C grep -aq '[^ -~]' "$INSTALL_SETTINGS"; then
    error "INSTALL_SETTINGS must contain plain ASCII text without control characters."
    return 1
  fi
  local key value
  local seen=" "
  local count=0
  while IFS='=' read -r key value || [ -n "$key$value" ]; do
    case "$key" in
    CONFIGURE_FIREWALL | CONFIGURE_LETSENCRYPT | ASSUME_SSL)
      [[ "$value" =~ ^(true|false)$ ]] || return 1
      ;;
    FQDN)
      valid_hostname "$value" || return 1
      ;;
    EMAIL)
      valid_email "$value" || return 1
      ;;
    PANEL_MAJOR_VERSION)
      [[ "$value" == 2 ]] || return 1
      ;;
    *)
      error "Invalid INSTALL_SETTINGS entry."
      return 1
      ;;
    esac
    if [[ "$seen" == *" $key "* ]]; then
      error "Duplicate INSTALL_SETTINGS entry."
      return 1
    fi
    seen+="$key "
    count=$((count + 1))
    printf -v "$key" '%s' "$value"
  done <"$INSTALL_SETTINGS"
  if [ "$count" != 6 ]; then
    error "INSTALL_SETTINGS is incomplete."
    return 1
  fi
  if [ "$CONFIGURE_LETSENCRYPT" == true ] && { is_ip_address "$FQDN" || [ "$FQDN" == localhost ]; }; then
    error "INSTALL_SETTINGS cannot enable Let's Encrypt for an IP address or localhost."
    return 1
  fi
  return 0
}

verify_fqdn() {
  bash -eo pipefail "$INSTALLER_DIR/lib/verify-fqdn.sh" "$1"
}

gen_passwd() {
  local length=$1
  local password=""
  while [ ${#password} -lt "$length" ]; do
    password=$(echo "$password""$(head -c 100 /dev/urandom | LC_ALL=C tr -dc "$password_charset")" | fold -w "$length" | head -n 1)
  done
  echo "$password"
}

# -------------------- MYSQL ------------------- #

check_database_connection() {
  mariadb -u root -e "SELECT 1;" >/dev/null || {
    error "Cannot connect to MariaDB as root. Configure root access in $HOME/.my.cnf before running the installer."
    return 1
  }
}

# MariaDB 10.3 on EL8 only provides the legacy mysql client name.
mariadb() {
  if type -P mariadb >/dev/null 2>&1; then
    command mariadb "$@"
  else
    command mysql "$@"
  fi
}

create_db_user() {
  local db_user_name="$1"
  local db_user_password="$2"
  local db_host="${3:-127.0.0.1}"
  db_user_password="${db_user_password//\'/\'\'}"

  output "Creating database user $db_user_name..."

  mariadb -u root <<SQL
SET SESSION sql_mode = 'NO_BACKSLASH_ESCAPES';
CREATE USER '$db_user_name'@'$db_host' IDENTIFIED BY '$db_user_password';
SQL
  mariadb -u root -e "FLUSH PRIVILEGES;"

  output "Database user $db_user_name created"
}

grant_all_privileges() {
  local db_name="$1"
  local db_user_name="$2"
  local db_host="${3:-127.0.0.1}"
  local db_identifier="\`$db_name\`"
  [ "$db_name" != "*" ] || db_identifier="*"

  output "Granting all privileges on $db_name to $db_user_name..."

  mariadb -u root -e "GRANT ALL PRIVILEGES ON $db_identifier.* TO '$db_user_name'@'$db_host' WITH GRANT OPTION;"
  mariadb -u root -e "FLUSH PRIVILEGES;"

  output "Privileges granted"

}

create_db() {
  local db_name="$1"
  local db_user_name="$2"
  local db_host="${3:-127.0.0.1}"

  output "Creating database $db_name..."

  mariadb -u root -e "CREATE DATABASE \`$db_name\`;"
  grant_all_privileges "$db_name" "$db_user_name" "$db_host"

  output "Database $db_name created"
}

# --------------- Package Manager -------------- #

update_repos() {
  local args=""
  
  [[ "$1" == true ]] && args="-qq"

  case "$OS" in
    ubuntu | debian)
      output "Updating package repositories..."
      if ! apt-get update -y $args; then
        error "Failed to update repositories."
        return 1
      fi
      ;;
    rocky | almalinux)
      # Skip since these distros auto-refresh metadata
      output "Skipping repository update (handled automatically on $OS)."
      ;;
    *)
      warning "Unsupported OS: $OS — skipping repository update."
      ;;
  esac
}


# First argument list of packages to install, second argument for quite mode
install_packages() {
  local args=""
  if [[ $2 == true ]]; then
    case "$OS" in
    ubuntu | debian) args="-qq" ;;
    *) args="-q" ;;
    esac
  fi

  # Eval needed for proper expansion of arguments
  case "$OS" in
  ubuntu | debian)
    eval apt-get -y $args install "$1"
    ;;
  rocky | almalinux)
    eval dnf -y $args install "$1"
    ;;
  esac
}

# ------------ User input functions ------------ #

valid_database_identifier() {
  [[ "$1" =~ ^[a-zA-Z0-9_]+$ && ${#1} -le 64 ]] || {
    error "Database names and usernames must contain only letters, numbers and underscores (maximum 64 characters)."
    return 1
  }
}

valid_admin_username() {
  [[ "$1" =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]+[a-zA-Z0-9]$ && ${#1} -le 191 ]] || {
    error "Username must be 3-191 characters, start and end with a letter or number, and contain only letters, numbers, dashes, underscores and periods."
    return 1
  }
}

valid_admin_name() {
  [[ "$1" =~ [^[:space:]] && ! "$1" =~ [[:cntrl:]] && ${#1} -le 191 ]] || {
    error "Name must be 1-191 characters without control characters."
    return 1
  }
}

valid_admin_password() {
  [[ ${#1} -ge 8 && "$1" =~ [^[:space:]] && ! "$1" =~ [[:cntrl:]] ]] || {
    error "Admin password must contain at least 8 characters and cannot be blank or contain control characters."
    return 1
  }
}

valid_panel_database_password() {
  [[ "$1" =~ [^[:space:]] && "$1" != *"'"* && "$1" != *'"'* && "$1" != *\\* && "$1" != *'$'* && ! "$1" =~ [[:cntrl:]] ]] || {
    error "Panel database password cannot be blank or contain quotes, backslashes, dollar signs or control characters."
    return 1
  }
}

is_yes() {
  [[ "$1" =~ ^[Yy]([Ee][Ss])?$ ]]
}

required_input() {
  local __resultvar=$1
  local result=''

  while [ -z "$result" ]; do
    echo -n "* ${2}"
    read -r result

    if [ -z "${3}" ]; then
      [ -z "$result" ] && result="${4}"
    else
      [ -z "$result" ] && error "${3}"
    fi
  done

  printf -v "$__resultvar" '%s' "$result"
}

email_input() {
  local __resultvar=$1
  local result=''

  while ! valid_email "$result"; do
    echo -n "* ${2}"
    read -r result
    [ -z "$result" ] && result="${4}"

    valid_email "$result" || error "${3}"
  done

  printf -v "$__resultvar" '%s' "$result"
}

password_input() {
  local __resultvar=$1
  local result=''
  local default="$4"

  while [ -z "$result" ]; do
    echo -n "* ${2}"

    # modified from https://stackoverflow.com/a/22940001
    while true; do
      IFS= read -r -s -n1 char || return 1
      [[ -z $char ]] && {
        printf '\n'
        break
      }                               # ENTER pressed; output \n and break.
      if [[ $char == $'\x7f' ]]; then # backspace was pressed
        # Only if variable is not empty
        if [ -n "$result" ]; then
          # Remove last char from output variable.
          result=${result%?}
          # Erase '*' to the left.
          printf '\b \b'
        fi
      else
        # Add typed char to output variable.
        result+=$char
        # Print '*' in its stead.
        printf '*'
      fi
    done
    [ -z "$result" ] && [ -n "$default" ] && result="$default"
    [ -z "$result" ] && error "${3}"
  done

  printf -v "$__resultvar" '%s' "$result"
}

ask_letsencrypt() {
  if [ "$CONFIGURE_FIREWALL" == false ]; then
    warning "Let's Encrypt requires port 80/443 to be opened! You have opted out of the automatic firewall configuration; use this at your own risk (if port 80/443 is closed, the script will fail)!"
  fi

  echo -e -n "* Do you want to automatically configure HTTPS using Let's Encrypt? (y/N): "
  read -r CONFIRM_SSL

  if is_yes "$CONFIRM_SSL"; then
    export CONFIGURE_LETSENCRYPT=true
  fi
}

# ------------------ Firewall ------------------ #

ask_firewall() {
  local __resultvar=$1

  case "$OS" in
  ubuntu | debian)
    echo -e -n "* Do you want to automatically configure UFW (firewall)? (y/N): "
    read -r CONFIRM_UFW

    if is_yes "$CONFIRM_UFW"; then
      printf -v "$__resultvar" '%s' true
    fi
    ;;
  rocky | almalinux)
    echo -e -n "* Do you want to automatically configure firewall-cmd (firewall)? (y/N): "
    read -r CONFIRM_FIREWALL_CMD

    if is_yes "$CONFIRM_FIREWALL_CMD"; then
      printf -v "$__resultvar" '%s' true
    fi
    ;;
  esac
}

install_firewall() {
  case "$OS" in
  ubuntu | debian)
    output ""
    output "Installing Uncomplicated Firewall (UFW)"

    if ! [ -x "$(command -v ufw)" ]; then
      update_repos true
      install_packages "ufw" true
    fi

    local ssh_port="${SSH_CONNECTION##* }"
    [[ -z "$ssh_port" || "$ssh_port" =~ ^[0-9]+$ ]] || return 1
    ufw allow "${ssh_port:-22}/tcp"
    ufw --force enable

    success "Enabled Uncomplicated Firewall (UFW)"

    ;;
  rocky | almalinux)

    output ""
    output "Installing FirewallD"+

    if ! [ -x "$(command -v firewall-cmd)" ]; then
      install_packages "firewalld" true
    fi

    systemctl --now enable firewalld >/dev/null

    success "Enabled FirewallD"

    ;;
  esac
}

firewall_allow_ports() {
  case "$OS" in
  ubuntu | debian)
    for port in $1; do
      ufw allow "$port"
    done
    ufw --force reload
    ;;
  rocky | almalinux)
    for port in $1; do
      firewall-cmd --zone=public --add-port="$port"/tcp --permanent
    done
    firewall-cmd --reload -q
    ;;
  esac
}

# ---------------- System checks --------------- #

# panel x86_64 check
check_os_x86_64() {
  if [ "${ARCH}" != "amd64" ]; then
    warning "Detected CPU architecture $CPU_ARCHITECTURE"
    warning "Using any other architecture than 64 bit (x86_64) will cause problems."

    echo -e -n "* Are you sure you want to proceed? (y/N):"
    read -r choice

    if ! is_yes "$choice"; then
      error "Installation aborted!"
      exit 1
    fi
  fi
}

# wings virtualization check
check_virt() {
  local virt_serv
  virt_serv=$(systemd-detect-virt || true)

  case "$virt_serv" in
  *openvz* | *lxc*)
    warning "Unsupported type of virtualization detected. Please consult with your hosting provider whether your server can run Docker or not. Proceed at your own risk."
    echo -e -n "* Are you sure you want to proceed? (y/N): "
    read -r CONFIRM_PROCEED
    if ! is_yes "$CONFIRM_PROCEED"; then
      error "Installation aborted!"
      exit 1
    fi
    ;;
  *)
    [ "$virt_serv" != "" ] && warning "Virtualization: $virt_serv detected."
    ;;
  esac

  if uname -r | grep -q "xxxx"; then
    error "Unsupported kernel detected."
    exit 1
  fi

  output "Check that the host supports Docker before continuing."
}

# Exit with error status code if user is not root
if [[ $EUID -ne 0 ]]; then
  error "This script must be executed with root privileges."
  exit 1
fi

if [ -z "$HOME" ]; then
  error "HOME must be set before running this script."
  exit 1
fi

# Detect OS
if [ -f /etc/os-release ]; then
  # freedesktop.org and systemd
  . /etc/os-release
  OS=$(echo "$ID" | awk '{print tolower($0)}')
  OS_VER=$VERSION_ID
elif type lsb_release >/dev/null 2>&1; then
  # linuxbase.org
  OS=$(lsb_release -si | awk '{print tolower($0)}')
  OS_VER=$(lsb_release -sr)
elif [ -f /etc/lsb-release ]; then
  # For some versions of Debian/Ubuntu without lsb_release command
  . /etc/lsb-release
  OS=$(echo "$DISTRIB_ID" | awk '{print tolower($0)}')
  OS_VER=$DISTRIB_RELEASE
elif [ -f /etc/debian_version ]; then
  # Older Debian/Ubuntu/etc.
  OS="debian"
  OS_VER=$(cat /etc/debian_version)
elif [ -f /etc/SuSe-release ]; then
  # Older SuSE/etc.
  OS="SuSE"
  OS_VER="?"
elif [ -f /etc/redhat-release ]; then
  # Older Red Hat, CentOS, etc.
  OS="Red Hat/CentOS"
  OS_VER="?"
else
  # Fall back to uname, e.g. "Linux <version>", also works for BSD, etc.
  OS=$(uname -s)
  OS_VER=$(uname -r)
fi

OS=$(echo "$OS" | awk '{print tolower($0)}')
if [ "$OS" == "debian" ] && [ -z "$OS_VER" ] && [ -f /etc/debian_version ]; then
  OS_VER=$(cat /etc/debian_version)
fi
OS_VER_MAJOR=$(echo "$OS_VER" | cut -d. -f1)
CPU_ARCHITECTURE=$(uname -m)

case "$CPU_ARCHITECTURE" in
x86_64)
  ARCH=amd64
  ;;
arm64 | aarch64)
  ARCH=arm64
  ;;
*)
  error "Only x86_64 and arm64 are supported!"
  exit 1
  ;;
esac

# Cache package and systemd unit differ between distribution families.
export CACHE_SERVICE="redis-server"
export PHP_BIN="/usr/bin/php8.3"
case "$OS" in
ubuntu)
  [[ "$OS_VER" =~ ^(22|24|26)\.04$ ]] && SUPPORTED=true
  export DEBIAN_FRONTEND=noninteractive
  ;;
debian)
  [ "$OS_VER_MAJOR" == "12" ] && SUPPORTED=true
  [ "$OS_VER_MAJOR" == "13" ] && SUPPORTED=true
  export DEBIAN_FRONTEND=noninteractive
  ;;
rocky | almalinux)
  [ "$OS_VER_MAJOR" == "8" ] && SUPPORTED=true
  [ "$OS_VER_MAJOR" == "9" ] && SUPPORTED=true
  [ "$OS_VER_MAJOR" == "10" ] && SUPPORTED=true
  PHP_BIN="/usr/bin/php"
  CACHE_SERVICE="redis"
  [ "$OS_VER_MAJOR" == "10" ] && CACHE_SERVICE="valkey"
  ;;
*)
  SUPPORTED=false
  ;;
esac

# exit if not supported
if [ "$SUPPORTED" == false ]; then
  output "$OS $OS_VER is not supported"
  error "Unsupported OS"
  exit 1
fi
