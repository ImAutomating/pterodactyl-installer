[![Automating — Pterodactyl Installer](wiki/automating.svg)](https://automating.pw)

**[Installer wiki](wiki/Home.md)** · [Requirements](wiki/Requirements.md) · [Upgrade from V1](wiki/Upgrade-from-V1.md) · [Recovery](wiki/Recovery.md) · [Support](wiki/Support.md)

Install Panel 2.x and Wings 1.x on a new Linux server, migrate an existing Panel from 1.15.3, or check for stable updates from one interactive menu.

> [!IMPORTANT]
> Automating V2 is an **unofficial release candidate**. Test on a disposable copy and verify an independent backup before changing a live server. Panel updates involve downtime. Removing Wings can delete game servers.

## Open the installer

Review the [launcher](https://github.com/ImAutomating/pterodactyl-installer/blob/release-v2/cpanel/pterodactyl.sh) and [V2 source](https://github.com/ImAutomating/pterodactyl-installer/tree/release-v2) first. Run this in a root Bash shell on the server you want to manage.

```bash
bash <(curl -fsSL https://automating.pw/pterodactyl.sh)
```

Opening the menu makes no installation changes. Choose **5** to check this host, or **10** to quit.

| What do you want to do? | Menu |
| --- | --- |
| [Install Panel](wiki/Install-Panel.md), [Wings](wiki/Install-Wings.md) or both | **0** Panel · **1** Wings · **2** Both |
| [Migrate Panel 1.15.3 to 2.0.0](wiki/Upgrade-from-V1.md) | **3** Check readiness · **4** Upgrade |
| [Check and apply stable updates](wiki/Updates.md) | **5** Check · **6** Panel · **7** Wings · **8** Both |
| [Remove components and their data](wiki/Uninstall.md) | **9** Uninstall |

Fresh installs and updates use stable releases within each supported major version. Each remote Wings node needs its own update check. Read the [release notes](wiki/Changelog.md) before scheduling maintenance.

## Credits and licence

V2 modifications © 2026 [Automating](https://automating.pw). Original [pterodactyl-installer](https://github.com/pterodactyl-installer/pterodactyl-installer) © 2018–2026 Vilhelm Prytz and contributors. Distributed under [GPL v3 or later](LICENSE). Independent of the official Pterodactyl project.
