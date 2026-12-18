# Uninstalling Panel or Wings

> [!CAUTION]
> Option **9** can permanently delete game servers, configuration and databases. To upgrade software, use [Updates](Updates.md) instead.

## Before you confirm

1. Confirm the hostname and identify every affected server. Stop incoming writes and arrange downtime.
2. Move or back up game files, Panel data, databases, `.env`, `APP_KEY` and node configuration off the host. Verify restoration on a separate machine.
3. [Open the installer](Getting-Started.md), choose **9** and answer separately for each detected component. Read the final summary. Press Enter at the final confirmation to abort.

## What can be removed?

**Panel** removal deletes the Panel directory and its web and worker configuration. Later prompts can drop a database and database user. Check every name carefully, particularly on shared machines.

**Wings** removal deletes the service, executable, configuration, Pterodactyl containers and `/var/lib/pterodactyl`, including game data stored there. Retained Docker images or named volumes do not guarantee recovery.

Review any certificate removal prompt for other sites that may depend on it. After removal, check remaining websites, services, firewall rules and DNS records.

---

[Automating · Installer wiki](Home.md) · [Menu](Getting-Started.md) · [Help](Support.md)
