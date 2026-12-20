#!/usr/bin/env bash
# Use real tarballs and the published launcher with a local replacement for curl.
set -euo pipefail
cd "$(dirname "$0")/.."
launcher=$PWD/dist/cpanel/pterodactyl.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export FIXTURES=$tmp
mkdir -p "$tmp/bin" "$tmp/source/pterodactyl-installer-master"
repo=$tmp/source/pterodactyl-installer-master
cp -R assets install.sh lib installers ui configs docs tests LICENSE "$repo/"
cat > "$tmp/bin/curl" <<'STUB'
#!/usr/bin/env bash
set -eu
[[ "${!#}" == https://github.com/ImAutomating/pterodactyl-installer/archive/refs/heads/master.tar.gz ]]
while [[ $1 != -o ]]; do shift; done
dirname "$2" > "$FIXTURES/workdir"
[[ -f "$FIXTURES/archive" ]] || exit 22
cp "$FIXTURES/archive" "$2"
STUB
chmod +x "$tmp/bin/curl"
export PATH="$tmp/bin:$PATH"
pack() { tar -czf "$tmp/archive" -C "$tmp/source" pterodactyl-installer-master; }
cleaned() { [[ ! -e "$(cat "$tmp/workdir")" ]]; }
reject() {
  if bash "$launcher" --version > "$tmp/stdout" 2> "$tmp/stderr"; then
    echo "Unexpected launcher success for $1" >&2
    exit 1
  fi
  [[ ! -s "$tmp/stdout" ]]
  cleaned
  echo "PASS launcher rejects $1"
}
(cd dist/cpanel && sha256sum -c pterodactyl.sh.sha256)
cmp cpanel/pterodactyl.sh "$launcher"
reject 'failed download'
echo '<html>not a release</html>' > "$tmp/archive"
reject 'HTML response'
pack
truncate -s -5 "$tmp/archive"
reject 'truncated archive'
pack
bash <(cat "$launcher") --version > "$tmp/actual"
bash assets/pteroinstaller.sh --version > "$tmp/expected"
bash install.sh --version | cmp "$tmp/expected" -
mv "$repo/assets" "$tmp/assets"
printf '%s\n' 'echo legacy' > "$repo/install.sh"
pack
bash "$launcher" --version > "$tmp/legacy"
grep -qx legacy "$tmp/legacy"
mv "$tmp/assets" "$repo/assets"
cp install.sh "$repo/"
pack
cmp "$tmp/expected" "$tmp/actual"
cleaned
echo 'PASS current release and --version'
bash <(cat "$launcher") --test-updates > "$tmp/simulation"
grep -Fq 'PASS update combined' "$tmp/simulation"
grep -Eq '^All [0-9]+ simulated update checks passed\.$' "$tmp/simulation"
cleaned
echo 'PASS launcher update simulation'
sed -i 's/^export SCRIPT_RELEASE=.*/export SCRIPT_RELEASE="test-next-release"/' "$repo/lib/releases.sh"
pack
bash "$launcher" --version | grep -F 'Automating test-next-release'
cleaned
echo 'PASS next release with unchanged launcher'
cat > "$repo/assets/pteroinstaller.sh" <<'STUB'
#!/usr/bin/env bash
read -r response
printf '%s/%s\n' "$1" "$response"
exit 17
STUB
pack
status=0
bash <(cat "$launcher") upgrade <<< 'Yes' > "$tmp/result" || status=$?
[[ $status == 17 && "$(cat "$tmp/result")" == upgrade/Yes ]]
cleaned
echo 'PASS arguments, interactive input, exit status and cleanup'
ln -s install.sh "$repo/link"
pack
reject 'symlink'
rm "$repo/link" "$repo/installers/upgrade.sh"
pack
reject 'missing module'
echo 'if then' > "$repo/installers/upgrade.sh"
pack
reject 'invalid shell syntax'
