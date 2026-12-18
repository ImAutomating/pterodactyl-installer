# Supported operating systems

These are the versions recognised by the Automating V2 installer. Passing the operating system check does not guarantee that the host has compatible packages, Docker support or a standard Panel layout.

| Linux distribution | Fresh installation menu | Panel migration and routine Panel updates |
| --- | --- | --- |
| Ubuntu | 22.04, 24.04, 26.04 | Standard native installation only |
| Debian | 12, 13 | Standard native installation only |
| Rocky Linux | 8, 9, 10 | Outside the automated Panel maintenance path |
| AlmaLinux | 8, 9, 10 | Outside the automated Panel maintenance path |

## Before opening the menu

- Use Bash with root access, a defined home directory, curl, tar, gzip, find, mktemp and flock. Release lookups need Python 3. Allow outbound HTTPS to GitHub, its API and download hosts.
- The architecture check recognises x86-64 and ARM64. Prefer x86-64 for Panel. The Panel installer warns on ARM64. Wings selects a binary for the detected architecture.
- Wings requires Docker support. On LXC or OpenVZ, confirm that the host can run Docker before proceeding.
- Leave space for the current files, the staged copy and backups. Check free space on both the Panel filesystem and the filesystem containing `/root`.

## Existing installations

**Panel** maintenance checks for `/var/www/pterodactyl`, NGINX with an enabled `pterodactyl.conf`, matching PHP CLI and FPM 8.3 or 8.4, Composer, an active `pteroq` worker, and a local MySQL-compatible database accessible through the MariaDB client and dump tools. A remote database, containerised Panel or custom layout needs a separate maintenance plan.

**Wings** updates expect an active systemd service using `/usr/local/bin/wings` and a regular `/etc/pterodactyl/config.yml` file. Run the installer on the node itself.

[Open the installer](Getting-Started.md) · [Check V1 readiness](Upgrade-from-V1.md)

---

[Automating · Installer wiki](Home.md) · [Menu](Getting-Started.md) · [Help](Support.md)
