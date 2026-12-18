# Backups and recovery

**If the installer reports that database changes may have started, keep the Panel offline.** Pause external traffic and billing jobs. Capture the failed state and the last error before making further changes. Avoid repeated upgrades, new application keys and automatic migration rollback.

## Find the right backup

The installer prints the exact private directory during maintenance. The following paths show the naming patterns. Use the directory matching the failed run.

| Operation | Local backup under `/root` | Recovery guide |
| --- | --- | --- |
| V1 migration | `automating-v1.*` | [Restore a V1 Panel](https://github.com/ImAutomating/pterodactyl-installer/blob/release-v2/docs/RECOVERY.md) |
| Panel 2.x update | `automating-panel.*` | [Restore a 2.x Panel](https://github.com/ImAutomating/pterodactyl-installer/blob/release-v2/docs/UPDATE-RECOVERY.md) |
| Wings update | `automating-wings.*` | Previous `wings` binary and `config.yml` only |

## Panel

1. Check the copy of `RECOVERY.md` in the backup directory. From that directory, run `sha256sum -c SHA256SUMS`. If files are missing or fail verification, use your independent snapshot.
2. Prefer a complete pre-change snapshot. If restoring manually, match the Panel files, database dump and `panel.env` from the same backup. Restoring the database discards later changes. Confirm the database name and restore to an empty target.
3. Check the site, PHP service, worker, login, API, nodes and schedules before allowing traffic. Reconcile changes made elsewhere during the outage.

## Wings

If the new binary fails to start, the updater attempts to restore the previous binary. Check the final message, `systemctl is-active wings` and the node in the Panel. If recovery failed, preserve the saved binary and configuration and [request help](Support.md). A successful Panel update remains in place.

**Back up game data independently.** Local maintenance backups do not cover a lost disk, a deleted host or the contents of game servers.

---

[Automating · Installer wiki](Home.md) · [Menu](Getting-Started.md) · [Help](Support.md)
