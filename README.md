# Automating · Pterodactyl Installer

Install and maintain Pterodactyl Panel and Wings from one interactive menu. This is an independent, unofficial project.

## Open the menu

Review the [current installer source](https://github.com/ImAutomating/pterodactyl-installer/tree/release-v2) first. Run this command in a Bash root shell on the Linux server you want to manage.

```bash
bash <(curl -fsSL https://automating.pw/pterodactyl.sh)
```

Opening the menu does not install or update anything. Choose **5** to check the versions on this host. Run the check separately on each remote Wings node.

| Option | Action |
| --- | --- |
| 0–2 | Install the latest stable Panel 2.x, Wings 1.x or both on a fresh server |
| 3 | Check whether a V1 Panel is ready to migrate |
| 4 | Migrate a standard Panel 1.15.3 installation to 2.0.0 |
| 5 | Compare installed versions with official stable releases |
| 6 | Update Panel within 2.x |
| 7 | Update Wings within 1.x |
| 8 | Update both components on this machine |
| 9 | Uninstall selected components, which can delete game servers |
| 10 | Quit |

## Before installing or updating

- Fresh installs and update checks need Python 3 and access to GitHub. The installer shows the selected stable versions before confirmation and checks each download against its published SHA-256 digest. For a combined install it looks up both releases before starting.
- Check the release notes, custom eggs, themes and billing integrations. Take an independent snapshot and verify that you can restore it. This release candidate has been tested with simulated services. Rehearse on a disposable copy before production use.
- Panel maintenance targets standard native Ubuntu or Debian installations with NGINX, PHP 8.3 or 8.4, a local database and the MariaDB client tools. Wings updates expect a running systemd service on x86-64 or ARM64.
- Review the proposed versions. Confirm with **yes** or **y** in any capitalisation. Press Enter to cancel. Routine updates skip missing or current components and exclude preview releases and downgrades.
- Panel updates involve downtime and refresh default eggs. Make copies of any customised defaults first. Wings briefly restarts on the selected host. Backups are local. If a database migration fails, keep the Panel offline until recovery is complete.

[Official Panel update guide](https://docs.pterodactyl.io/v2/panel/updating) · [Official Wings update guide](https://docs.pterodactyl.io/v2/wings/upgrading) · [V1 migration guide](https://docs.pterodactyl.io/v2/upgrading/upgrading-from-v1)

## Credits and licence

V2 modifications © 2026 [Automating](https://automating.pw).

Original [pterodactyl-installer](https://github.com/pterodactyl-installer/pterodactyl-installer) © 2018–2026 Vilhelm Prytz and contributors. Distributed under [GPL v3 or later](LICENSE).
