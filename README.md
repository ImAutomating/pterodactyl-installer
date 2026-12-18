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

## Publishing on automating.pw

Run `bash scripts/release.sh` from a reviewed checkout to test and build the two static files. The distribution embeds the scripts, templates, recovery instructions and licence as readable text. It requires no separate installer server, shared temporary library or external IP lookup. Package managers, Composer and official software downloads still require internet access. Pinned Panel and Wings assets and their SHA-256 digests are in [lib/releases.sh](lib/releases.sh). Review these pins before each release.

In cPanel, open **Domains**, find **automating.pw** and open its document root in File Manager. Upload just `dist/pterodactyl.sh` and `dist/pterodactyl.sh.sha256` as static files with permissions 0644. Check existing filenames before replacing them. Keep the website index, rewrite rules and DNS unchanged. Never execute the installer on the cPanel hosting account.

From a separate machine, verify the public download against the checksum from your reviewed build. Do this before posting the link.

```bash
curl -fsS --proto '=https' https://automating.pw/pterodactyl.sh -o pterodactyl.sh
sha256sum -c dist/pterodactyl.sh.sha256
bash pterodactyl.sh --version
```

Publish the matching SHA-256 independently with the release. Once verified, run `sudo bash pterodactyl.sh` on the intended server. Keep the matching source revision available with the release.

## Credits and licence

Original installer copyright © 2018–2026 Vilhelm Prytz and contributors. Fork maintained by [ImAutomating](https://github.com/ImAutomating/pterodactyl-installer). Changes dated 18 December 2026. Distributed under [GPL v3 or later](LICENSE). No affiliation with the official Pterodactyl project.
