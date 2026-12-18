# Automating · Pterodactyl Installer V2

Independent, unofficial Bash installer for **Panel 2.0.0** and **Wings 1.13.6**. Based on the GPL-licensed [pterodactyl-installer project](https://github.com/pterodactyl-installer/pterodactyl-installer).

**Release candidate.** Tested with isolated fixtures. Run a complete install and a migration rehearsal on a disposable VM before using this build on a customer server. The target download address is `https://automating.pw/pterodactyl.sh`. Check its deployment and checksum before distributing the command.

## Start from this checkout

On a trusted Linux checkout run `bash tests/run.sh` to build and test the standalone installer. The tests require no root account. Review the source and use a root shell on the **target Linux server** for the menu.

```bash
bash install.sh --version
sudo bash install.sh
```

| Action | What happens |
| --- | --- |
| `panel` | Fresh Panel with PHP, MariaDB, Redis, NGINX, cron, queue worker and optional TLS and firewall configuration. |
| `wings` | Docker, Wings and a systemd unit. Create the node in the Panel and supply its configuration before starting Wings. |
| `both` | Panel first, then a separate confirmation for Wings. Reuses the Panel hostname and certificate choices. |
| `check` | Inspects a native V1 host, services, NGINX layout, PHP and database without changing the Panel or its database. |
| `upgrade` | Repeats the checks. Type `yes` or `y` in any capitalisation to proceed. Any other input cancels the upgrade. |
| `uninstall` | Destructive removal with separate prompts. Removing Wings can delete game servers. Never use this to upgrade. |

For an initial VM trial use Ubuntu 24.04 with systemd. The inherited fresh-install paths recognise Ubuntu 22.04/24.04/26.04, Debian 12/13, Rocky Linux and AlmaLinux 8–10 on x86-64 or ARM64. These combinations have not all been validated. Use a clean VM. Check SSH access, inbound ports, Docker compatibility, DNS and backups before enabling firewall rules. Avoid opening MySQL to the public internet.

## Moving a Panel from V1

Read the [official migration guide](https://docs.pterodactyl.io/v2/upgrading/upgrading-from-v1) and [rehearse on a copy](https://docs.pterodactyl.io/v2/upgrading/testing-the-upgrade). Older Panels must first reach the official **1.15.3** build using the [1.x update procedure](https://docs.pterodactyl.io/v1/panel/updating). Do not unpack 2.x over a V1 installation.

This path expects a standard native Ubuntu/Debian installation at `/var/www/pterodactyl` with www-data, PHP CLI and matching FPM 8.3 or 8.4 including intl, Composer 2, active pteroq and the standard enabled NGINX site at `/etc/nginx/sites-available/pterodactyl.conf`. It expects a local MySQL-compatible database on port 3306, the MariaDB client and dump utility, local database administrator access by socket, a standard .env and no cached Laravel configuration. Custom web stacks, remote databases, containers and modified Panels need a separate review.

1. Take an independent restorable off-host snapshot. Check free space for the new tree, the SQL dump and the archive. Check any themes, integrations and billing modules, particularly consumers of the removed nest API. Pause provisioning jobs and arrange downtime.
2. Run `sudo bash install.sh check`. Fix any reported blockers. A passing check alone does not confirm that the database migrations or third-party integrations will work.
3. Run `sudo bash install.sh upgrade` and confirm the detected database. The installer prepares a verified V2 release alongside V1, preserves .env and APP_KEY, stops the queue during maintenance, saves a database dump, archive and NGINX configuration under `/root/automating-v1.*`, validates the assets rule and migrates without seeding.
4. On success check login, nodes, console, file access, schedules, worker and egg tags. Keep `/var/www/pterodactyl-1.x` and the private backup directory until verified. No Wings update is performed by this action.

If a failure occurs before migration, the script attempts to bring V1 back online after maintenance begins. Once migration starts, **no database rollback is attempted**. Use [the recovery guide](docs/RECOVERY.md), also copied into each backup. A local archive alone cannot protect against disk loss.

## One-time cPanel setup

The file at `https://automating.pw/pterodactyl.sh` is a small static launcher. At each invocation **the target server** downloads one snapshot of [release-v2](https://github.com/ImAutomating/pterodactyl-installer/tree/release-v2) over HTTPS, checks the archive and required shell scripts, then runs that snapshot from a temporary directory. A later publication cannot change the files in a running session. There is no scheduled updater and no GitHub token on the website.

1. Run `bash scripts/release.sh` locally to build and test. In cPanel open the document root for **automating.pw** and replace the two old files with **only the files inside `dist/cpanel/`**. Use permissions 0644. Leave the rest of the website intact. The larger `dist/pterodactyl.sh` is the standalone build for offline inspection and pinned runs.
2. If the previous files were cached, purge those two URLs. From the reviewed checkout on a separate machine, compare the public launcher with the locally built checksum and check the installer version.

```bash
curl -fsS --proto '=https' https://automating.pw/pterodactyl.sh -o pterodactyl.sh
sha256sum -c dist/cpanel/pterodactyl.sh.sha256
bash pterodactyl.sh --version
```

3. With the expected V2 version displayed, the existing command works in a Bash root shell on the intended Linux host. Never run this on the cPanel hosting account.

```bash
bash <(curl -fsSL https://automating.pw/pterodactyl.sh)
```

The server needs Bash, curl, GNU tar, gzip, find, coreutils and HTTPS access to GitHub and its archive host. A download failure stops the launcher. The cPanel checksum covers only the launcher. The installer source is trusted via HTTPS and control of the GitHub release branch. Anyone able to change that branch or the hosted script can change code executed as root. Restrict write access and protect the branch against force pushes. Use the standalone build from a reviewed commit when you need a fixed version.

## Publishing subsequent versions

Keep work in progress on `automating-v2` or another development branch. The launcher follows only `release-v2`. To publish a tested update, advance that branch to the reviewed commit on GitHub. This can also be done from a clean Git checkout with push access.

```bash
bash scripts/release.sh --publish
```

The command tests an archive of the exact local HEAD and makes a normal fast-forward push to `ImAutomating/pterodactyl-installer`. A failed test or divergent branch stops publication. The command without `--publish` stays local. To roll back, revert the faulty changes in a new commit and publish that revision. The next run fetches the published update. Only a change to the launcher itself requires another cPanel upload.

The installer still pins the official Panel and Wings assets and verifies their SHA-256 digests in [lib/releases.sh](lib/releases.sh). Changing the installer does not automatically upgrade any installed Panel or Wings.

## Credits and licence

Original installer copyright © 2018–2026 Vilhelm Prytz and contributors. Fork maintained by [ImAutomating](https://github.com/ImAutomating/pterodactyl-installer). Changes dated 18 December 2026. Distributed under [GPL v3 or later](LICENSE). No affiliation with the official Pterodactyl project.
