[![Automating — Pterodactyl Installer](wiki/automating.svg)](https://automating.pw)

**[Installer wiki](https://github.com/ImAutomating/pterodactyl-installer/wiki)** · [Requirements](https://github.com/ImAutomating/pterodactyl-installer/wiki/Requirements) · [Upgrade from V1](https://github.com/ImAutomating/pterodactyl-installer/wiki/Upgrade-from-V1) · [Recovery](https://github.com/ImAutomating/pterodactyl-installer/wiki/Recovery) · [Support](https://github.com/ImAutomating/pterodactyl-installer/wiki/Support)

Install Panel 2.x and Wings 1.x on a new Linux server, migrate an existing Panel from 1.15.3, or check for stable updates from one interactive menu.

> [!IMPORTANT]
> Automating V2 is an **unofficial release candidate**. Test on a disposable copy and verify an independent backup before changing a live server. Panel updates involve downtime. Removing Wings can delete game servers.

## Open the installer

Review the [launcher](https://github.com/ImAutomating/pterodactyl-installer/blob/master/cpanel/pterodactyl.sh) and [V2 source](https://github.com/ImAutomating/pterodactyl-installer/tree/master) first. Run this in a root Bash shell on the server you want to manage.

```bash
bash <(curl -fsSL https://automating.pw/pterodactyl.sh)
```

The launcher runs [assets/pteroinstaller.sh](assets/pteroinstaller.sh) from a complete release archive. Keep its sibling directories together. The root `install.sh` forwards older launchers to the same script.

Opening the menu makes no installation changes. Choose **5** to check this host, or **10** to quit.

| What do you want to do? | Menu |
| --- | --- |
| [Install Panel](https://github.com/ImAutomating/pterodactyl-installer/wiki/Install-Panel), [Wings](https://github.com/ImAutomating/pterodactyl-installer/wiki/Install-Wings) or both | **0** Panel · **1** Wings · **2** Both |
| [Migrate Panel 1.15.3 to 2.0.0](https://github.com/ImAutomating/pterodactyl-installer/wiki/Upgrade-from-V1) | **3** Check readiness · **4** Upgrade |
| [Check and apply stable updates](https://github.com/ImAutomating/pterodactyl-installer/wiki/Updates) | **5** Check · **6** Panel · **7** Wings · **8** Both |
| [Remove components and their data](https://github.com/ImAutomating/pterodactyl-installer/wiki/Uninstall) | **9** Uninstall |

Fresh installs and updates use stable releases within each supported major version. Each remote Wings node needs its own update check. Read the [release notes](https://github.com/ImAutomating/pterodactyl-installer/wiki/Changelog) before scheduling maintenance.

## Credits and licence

V2 modifications © 2026 [Automating](https://automating.pw). Original [pterodactyl-installer](https://github.com/pterodactyl-installer/pterodactyl-installer) © 2018–2026 Vilhelm Prytz and contributors. Distributed under [GPL v3 or later](LICENSE). Independent of the official Pterodactyl project.

## Support and contributions

For help, open a ticket in [Automating Discord](https://discord.gg/automating). Follow the [support checklist](https://github.com/ImAutomating/pterodactyl-installer/wiki/Support) and remove secrets from logs.

Work from `master` and run `bash scripts/release.sh` before opening a pull request. Include what changed and how you tested it. The standalone installer is built in `dist/`. The website serves `cpanel/pterodactyl.sh`, which downloads the current `master` archive.

[GitHub Sponsors](https://github.com/sponsors/ImAutomating) · [Ko-fi](https://ko-fi.com/automating)
