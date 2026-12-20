#!/usr/bin/env bash
set -eo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAILED $*" >&2; exit 1; }
for file in install.sh assets/pteroinstaller.sh {cpanel,installers,lib,ui,scripts,tests}/*.sh; do bash -n "$file"; done
bash scripts/build.sh
cp dist/pterodactyl.sh "$tmp/standalone.sh"
bash scripts/build.sh
cmp "$tmp/standalone.sh" dist/pterodactyl.sh
(cd dist && sha256sum -c pterodactyl.sh.sha256)
(cd "$tmp" && bash standalone.sh --version) | grep -F 'latest stable Panel 2.x and Wings 1.x'
if bash "$tmp/standalone.sh" invalid >/dev/null 2>&1; then fail "Unknown action"; fi
if grep -Eq 'pterodactyl-installer[.]se|/tmp/lib[.]sh|2[.]0-develop|raw[.]githubusercontent[.]com' dist/pterodactyl.sh; then fail "Remote modules"; fi
bash tests/launcher.sh
bash tests/menu.sh
(cd "$tmp" && bash standalone.sh --test-updates)
source lib/releases.sh
(
  # download_verified uses this local curl replacement.
  # shellcheck disable=SC2329
  curl() { printf 'sample' > "${@: -2:1}"; }
  digest=$(printf 'sample' | sha256sum | cut -d' ' -f1)
  download_verified test "$digest" "$tmp/data"
  if download_verified test "$MIGRATION_PANEL_SHA256" "$tmp/data" 2>/dev/null; then fail "Bad digest"; fi
  if ARCH=x86 download_asset wings 1.13.6 "$digest" "$tmp/data"; then fail "CPU validation"; fi
)
source installers/upgrade.sh
for site in configs/nginx*.conf; do
  render_site <(sed '/location \^~ \/assets\//,+4d' "$site") | diff -u "$site" -
done
for scenario in wrong_version previous invalid_env assets ambiguous cached cancel negative partial blank padded composer dump nginx migrate switch accept-{YES,Yes,yes,y,Y,yEs}; do
  root=$tmp/$scenario
  mkdir "$root"
  result=0
  bash tests/upgrade.sh "$scenario" "$root" > "$root/log" 2>&1 || result=$?
  if [[ "$scenario" != accept-* && "$result" == 0 ]]; then fail "$scenario did not stop"; fi
  case "$scenario" in
    cancel|negative|partial|blank|padded)
      grep -Fq 'Cancelled without upgrading.' "$root/log" || fail "$scenario confirmation"
      if compgen -G "$root/automating-v1.*" >/dev/null; then fail "$scenario started staging"; fi
      ;;
    accept-*)
      if (( result )); then cat "$root/log"; fail "$scenario"; fi
      cmp "$root/panel-1.x/.env" "$root/panel/.env"
      cmp "$root"/automating-v1.*/panel.env "$root/panel/.env"
      (cd "$root"/automating-v1.* && sha256sum -c SHA256SUMS)
      grep -qx V2 "$root/panel/artisan"
      grep -qF 'location ^~ /assets/' "$root/site"
      grep -q ' migrate --force --no-interaction' "$root/events"
      grep -q 'panel up' "$root/events"
      ;;
    migrate|switch)
      grep -q 'Keep the Panel offline' "$root/log" || fail "$scenario recovery"
      [[ -s "$root"/events ]]
      if grep -q 'panel up' "$root/events"; then fail "$scenario reopened"; fi
      [[ -s "$(find "$root" -name panel.sql)" ]]
      ;;
    dump|nginx)
      grep -q 'panel up' "$root/events" || fail "$scenario missing recovery"
      grep -q 'start pteroq' "$root/events"
      cmp "$root/site" "$root/original"
      ;;
    *)
      if [[ -e "$root/events" ]] && grep -Eq ' down|stop pteroq| migrate' "$root/events"; then fail "$scenario downtime"; fi
      cmp "$root/site" "$root/original"
      ;;
  esac
  echo "PASS $scenario"
done
