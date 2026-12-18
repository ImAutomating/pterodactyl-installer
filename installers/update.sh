#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Automating
# On-demand updates only. Keep major migrations separate from routine maintenance.
set -eo pipefail
# shellcheck source=installers/upgrade.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/upgrade.sh"

wings_version() {
  local result line
  # Official builds can embed v1.x.y while the CLI adds another literal v.
  result=$("$1" version 2>&1) || return 1
  while IFS= read -r line; do
    if [[ "$line" =~ ^[[:space:]]*[Ww]ings[[:space:]]+v{0,2}([0-9]+\.[0-9]+\.[0-9]+)[[:space:]]*$ ]]; then
      echo "${BASH_REMATCH[1]}"
      return 0
    fi
  done <<< "$result"
  return 1
}

plan_component() {
  local component=$1 current major info target digest label
  case "$component" in
    panel)
      label=Panel
      major=2
      if [[ ! -e "$live" ]]; then output "Panel is absent on this host."; return 0; fi
      current=$(panel_version "$live") || die "Cannot read the Panel version."
      if [[ "$current" =~ ^1\.[0-9]+\.[0-9]+$ ]]; then
        output "Panel $current needs the separate V1 upgrade path (options 3 and 4)."
        [[ "$action" == updates ]] || die "Refusing a major version change."
        return 0
      fi
      ;;
    wings)
      label=Wings
      major=1
      if [[ ! -e "$binary" ]]; then output "Wings is absent on this host."; return 0; fi
      [[ -f "$binary" && ! -L "$binary" && -x "$binary" ]] || die "Expected a regular Wings executable."
      if ! current=$(wings_version "$binary"); then
        warning "Unable to read a stable Wings version. Check the output of '$binary version'."
        [[ "$action" == updates ]] || die "No update started."
        return 0
      fi
      ;;
  esac
  [[ "$current" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "${current%%.*}" == "$major" ]] ||
    die "Unsupported $label version. Only stable $major.x builds are eligible."
  info=$(latest_release "$component") ||
    die "Release check failed. No update started."
  read -r target digest <<< "$info"
  [[ "$target" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "${target%%.*}" == "$major" && "$digest" =~ ^[0-9a-f]{64}$ ]] ||
    die "Invalid $label release metadata."
  output "$label installed $current | latest stable $major.x release $target"
  if [[ "$target" == "$current" ]]; then
    output "$label is up to date."
  elif [[ "$(printf '%s\n' "$current" "$target" | sort -V | tail -1)" != "$target" ]]; then
    warning "$label is newer than the published release. Skipping downgrade."
  else
    output "Update available. https://github.com/pterodactyl/$component/releases/tag/v$target"
    if [[ "$component" == panel ]]; then
      panel_current=$current
      panel_target=$target
      panel_digest=$digest
    else
      wings_current=$current
      wings_target=$target
      wings_digest=$digest
    fi
  fi
}

# Run in its own shell so Panel recovery cannot run on a later Wings failure.
apply_panel() (
  backup=$(mktemp -d "$backup_root/automating-panel.XXXXXXXX")
  stage=$(mktemp -d "${live%/*}/.automating-update.XXXXXXXX")
  old="$stage.previous"
  [[ ! -e "$old" && ! -L "$old" ]] || die "Previous path is occupied."
  phase=staging
  site_changed=no
  trap on_exit EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM HUP
  output "Backing up Panel $panel_current and database $db in $backup"
  cp "$INSTALLER_DIR/docs/UPDATE-RECOVERY.md" "$backup/RECOVERY.md"
  printf '%s\n' "$old" > "$backup/previous-directory"
  printf '%s\n' "$db" > "$backup/database-name"
  cp -p "$site" "$backup/nginx.conf"
  chown www-data:www-data "$stage"
  snapshot_panel

  # Preserve storage, custom assets and settings. Never overlay the live directory.
  as_web cp -a --no-preserve=ownership "$live/." "$stage/"
  as_web tar --no-same-owner -xzf - -C "$stage" < "$work/panel.tar.gz"
  [[ "$(panel_version "$stage")" == "$panel_target" && -f "$stage/artisan" && -f "$stage/composer.lock" ]] ||
    die "The staged Panel does not match the requested release."
  cmp -s "$backup/panel.env" "$stage/.env" || die "Panel environment changed."
  (
    cd "$stage"
    as_web env COMPOSER_HOME="$stage/.composer" "$php" "$(command -v composer)" install --no-dev --no-interaction --optimize-autoloader
    as_web "$php" "$(command -v composer)" check-platform-reqs --no-dev
  )
  [[ "$(database_identity "$stage")" == "$identity" ]] || die "Staged database identity changed."
  artisan "$stage" down
  artisan "$stage" view:clear
  artisan "$stage" config:clear
  phase=migration
  artisan "$stage" migrate --seed --force --no-interaction
  cmp -s "$backup/panel.env" "$stage/.env" || die "Environment changed during migration."
  phase=switch
  mv -T "$live" "$old"
  mv -T "$stage" "$live"
  chmod 0755 "$live"
  systemctl restart "$fpm"
  systemctl start pteroq
  systemctl is-active --quiet pteroq
  artisan "$live" up
  phase=complete
  success "Panel updated to $panel_target. Keep $backup and $old until verified."
)

wings_preflight() {
  [[ -f "$config" && ! -L "$config" ]] || die "Expected a standard Wings configuration at $config."
  systemctl is-active --quiet wings || die "Wings must be running before an update."
  local service
  service=$(systemctl show wings --property=ExecStart --value)
  [[ "$service" == *"path=$binary "* || "$service" == *"path=$binary;"* ]] ||
    die "The Wings service points to another executable."
}

wings_exit() {
  local status=$?
  trap - EXIT
  set +e
  if (( status != 0 )) && [[ "$restore" == yes ]]; then
    echo "Wings update failed. Attempting to restore $wings_current from $saved." >&2
    if install -m 0755 "$saved/wings" "$next" && mv -fT "$next" "$binary" &&
       systemctl restart wings && systemctl is-active --quiet wings; then
      echo "Previous Wings binary restored." >&2
    else
      echo "Wings recovery needs attention. Original executable and configuration in $saved." >&2
    fi
  fi
  rm -f "$next"
  exit "$status"
}

apply_wings() (
  [[ "$(wings_version "$binary")" == "$wings_current" ]] || die "Wings changed since the check."
  saved=$(mktemp -d "$backup_root/automating-wings.XXXXXXXX")
  output "Backing up Wings in $saved"
  install -m 0755 "$binary" "$saved/wings"
  install -m 0600 "$config" "$saved/config.yml"
  cmp "$saved/wings" "$binary"
  cmp "$saved/config.yml" "$config"
  next=$(mktemp "${binary}.next.XXXXXXXX")
  restore=no
  trap wings_exit EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM HUP
  install -m 0755 "$work/wings" "$next"
  [[ "$(wings_version "$next")" == "$wings_target" ]] || die "Unexpected version in the Wings download."
  restore=yes
  systemctl stop wings
  mv -fT "$next" "$binary"
  systemctl start wings
  sleep 3
  systemctl is-active --quiet wings
  [[ "$(wings_version "$binary")" == "$wings_target" ]] || die "Wings version check failed."
  restore=no
  success "Wings updated to $wings_target. Keep $saved until verified."
)

run_updates() {
  local action=$1 answer
  panel_target=
  wings_target=
  case "$action" in
    updates|update-both) plan_component panel; plan_component wings ;;
    update-panel) plan_component panel ;;
    update-wings) plan_component wings ;;
    *) die "Unknown update action." ;;
  esac
  if [[ "$action" == updates || -z "$panel_target$wings_target" ]]; then return 0; fi
  if [[ -n "$panel_target" ]]; then
    preflight update
    warning "Panel maintenance and database migrations will run. Changes to default eggs can be overwritten. Take an independent snapshot first."
  fi
  if [[ -n "$wings_target" ]]; then
    wings_preflight
    warning "Wings will restart on this node. Check compatibility with your Panel first."
  fi
  if ! IFS= read -rp "Apply the listed updates? (yes/y or Enter to cancel) " answer || ! is_yes "$answer"; then
    output "Cancelled without updating."
    return 0
  fi
  work=$(mktemp -d "$backup_root/automating-download.XXXXXXXX")
  trap 'rm -rf -- "$work"' EXIT
  # Verify every selected asset before interrupting either service.
  if [[ -n "$panel_target" ]]; then
    download_asset panel "$panel_target" "$panel_digest" "$work/panel.tar.gz"
    tar -tzf "$work/panel.tar.gz" >/dev/null
  fi
  if [[ -n "$wings_target" ]]; then
    download_asset wings "$wings_target" "$wings_digest" "$work/wings"
  fi
  if [[ -n "$panel_target" ]]; then apply_panel; fi
  if [[ -n "$wings_target" ]]; then apply_wings; fi
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  # shellcheck source=lib/lib.sh
  source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)/lib/lib.sh"
  panel_paths
  binary=/usr/local/bin/wings
  config=/etc/pterodactyl/config.yml
  run_updates "${1:-updates}"
fi
