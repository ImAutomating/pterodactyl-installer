#!/usr/bin/env bash
set -eo pipefail
command -v python3 >/dev/null || { echo "The simulation requires Python 3." >&2; exit 1; }
passed=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for scenario in double-v unknown-wings preview-wings check-only up-to-date newer missing cancel v1 beta bad-digest no-hash invalid-api \
  bad-panel composer-failure migration-failure wings-failure wings-only panel-only combined pagination; do
  d=$tmp/$scenario
  mkdir "$d"
  trap 'cat "$d/log"; echo "Update fixture failed: $scenario" >&2' ERR
  status=0
  bash tests/update.sh "$scenario" "$d" > "$d/log" 2>&1 || status=$?
  case "$scenario" in
    preview-wings|v1|beta|bad-digest|no-hash|invalid-api|bad-panel|composer-failure|migration-failure|wings-failure)
      (( status != 0 )) ;;
    *) (( status == 0 )) ;;
  esac
  if compgen -G "$d/backups/automating-download.*" >/dev/null; then exit 1; fi
  case "$scenario" in
    unknown-wings|preview-wings|check-only|up-to-date|newer|missing|cancel|v1|beta|bad-digest|no-hash|invalid-api)
      [[ -z "$(ls -A "$d/backups")" ]]
      if [[ -s "$d/events" ]] && grep -Eq '^(stop|start|restart) ' "$d/events"; then exit 1; fi
      case "$scenario" in
        unknown-wings|preview-wings) grep -q 'Unable to read a stable Wings version' "$d/log" ;;
        check-only) grep -q 'Panel installed 2.0.9' "$d/log"; grep -q 'Wings installed 1.13.5' "$d/log"; [[ ! -e "$d/events" ]] ;;
        up-to-date)
          grep -Fq 'Panel is up to date.' "$d/log"
          grep -Fq 'Wings is up to date.' "$d/log"
          [[ ! -e "$d/events" ]] ;;
        bad-digest) grep -q 'verification failed' "$d/log" ;;
        no-hash) grep -q 'SHA-256' "$d/log" ;;
        cancel) grep -q 'Cancelled' "$d/log" ;;
      esac
      ;;
    bad-panel|composer-failure)
      grep -q 'panel up' "$d/events"
      grep -Fq '2.0.9' "$d/panel/config/app.php"
      grep -Fq '1.13.5' "$d/bin/wings" ;;
    migration-failure)
      grep -q 'Keep the Panel offline' "$d/log"
      if grep -q 'panel up' "$d/events"; then exit 1; fi
      grep -Fq '1.13.5' "$d/bin/wings" ;;
    wings-failure)
      grep -q 'Previous Wings binary restored' "$d/log"
      grep -Fq '1.13.5' "$d/bin/wings"
      grep -Fq '2.0.10' "$d/panel/config/app.php"
      grep -q 'restart wings' "$d/events" ;;
    *)
      if [[ "$scenario" == wings-only ]]; then
        grep -Fq '2.0.9' "$d/panel/config/app.php"
        grep -q 'wings_linux_arm64' "$d/requests"
      else
        grep -Fq '2.0.10' "$d/panel/config/app.php"
        grep -q 'migrate --seed --force' "$d/events"
        grep -q 'panel up' "$d/events"
        grep -q 'keep' "$d/panel/storage/data"
        cmp "$d"/backups/automating-panel.*/panel.env "$d/panel/.env"
        (cd "$d"/backups/automating-panel.* && sha256sum -c --status SHA256SUMS)
      fi
      if [[ "$scenario" == panel-only ]]; then
        grep -Fq '1.13.5' "$d/bin/wings"
      else
        grep -Fq '1.13.6' "$d/bin/wings"
        grep -Fq '1.13.5' "$d"/backups/automating-wings.*/wings
        cmp "$d"/backups/automating-wings.*/config.yml "$d/config.yml"
        grep -q 'start wings' "$d/events"
      fi
      ;;
  esac
  echo "PASS update $scenario"
  passed=$((passed + 1))
done
echo "All $passed simulated update checks passed."
