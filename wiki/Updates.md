# Updating Panel and Wings

[Open the menu](Getting-Started.md) on the machine you want to update. Run **5** first. It compares installed versions with stable Panel 2.x and Wings 1.x releases on GitHub. A missing component is skipped. If both versions are current, there is nothing to install.

| Option | What happens after confirmation |
| --- | --- |
| **6** | Panel enters maintenance. The updater backs up the database and files, stages the new version and runs migrations. Default eggs may be refreshed. |
| **7** | Wings backs up its binary and configuration, replaces the binary and restarts on this node. |
| **8** | The updater applies eligible changes on this host, Panel first. A later Wings failure leaves a successful Panel update in place. |

Before confirming, read the release notes, test compatibility, save any customised default eggs and verify an independent snapshot. Review the displayed targets. Press Enter to cancel or type `yes` to proceed. Downloads are checked against the published SHA-256 digests before service interruption.

Afterwards, run **5** again, sign in and check node connectivity and scheduled jobs. Repeat on each remote node. If a change failed, follow [Recovery](Recovery.md).

## Test when everything is current

From a normal user account, run the simulation without sudo.

```bash
bash <(curl -fsSL https://automating.pw/pterodactyl.sh) --test-updates
```

The launcher downloads the installer. The tests then use temporary files, simulated releases, database operations and services. They exercise checksums, backups, version selection, file replacement and failure handling. Look for the final line confirming that all simulated checks passed.

A simulation cannot verify your own database migration or restart a real node. To rehearse those steps, use a disposable VM with an older supported stable version and separate test credentials. Keep your live installation at its current version.

[Official Panel updates](https://docs.pterodactyl.io/v2/panel/updating) · [Official Wings upgrades](https://docs.pterodactyl.io/v2/wings/upgrading)

---

[Automating · Installer wiki](Home.md) · [Menu](Getting-Started.md) · [Help](Support.md)
