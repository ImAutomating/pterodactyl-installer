# Upgrading from Panel V1

**Option 4 migrates Panel 1.15.3 to 2.0.0.** For earlier versions, follow the [official upgrade guide](https://docs.pterodactyl.io/v2/upgrading/upgrading-from-v1) to prepare 1.15.3 first. For a Panel already on 2.x, use [routine updates](Updates.md).

## Before the maintenance window

1. Check the [native installation requirements](Requirements.md). Test a separate copy with your themes, extensions, billing integrations and custom eggs.
2. Take an independent snapshot and verify that you can restore it. Keep the database, `.env` and original `APP_KEY` together. Back up game data separately.
3. [Open the menu](Getting-Started.md) and choose **3**. This checks readiness without migrating the database. Review free space and resolve any warnings. A previous `/var/www/pterodactyl-1.x` directory needs investigation before proceeding.

## During the upgrade

Pause billing jobs and incoming changes. Choose **4** and review the detected version, PHP and database. Confirm with `YES`, `yes` or `y` when ready. Record the private backup location.

The installer stages V2 alongside V1, backs up the Panel, adjusts the NGINX assets route, runs database migrations and switches directories. It keeps the previous tree at `/var/www/pterodactyl-1.x` on success. Wings and game files are outside this migration.

## Before reopening

Verify login, node access, queues, scheduled tasks, eggs, billing and API integrations. Keep the old directory and backup until verification is complete. Use **5** afterwards to check for newer 2.x releases.

**If migration fails**, keep the Panel offline. There is no automatic database rollback. Follow [Backups and recovery](Recovery.md).

---

[Automating · Installer wiki](Home.md) · [Menu](Getting-Started.md) · [Help](Support.md)
