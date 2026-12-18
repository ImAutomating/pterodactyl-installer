# Recover a Panel 2.x update

Keep this folder private. The SQL dump, environment file and application archive are a matched set.

Before database migration, the installer tries to bring the previous Panel and queue worker back online if staging fails. Verify them. After migration starts, keep the Panel offline and pause billing, jobs and web traffic. A power failure may bypass cleanup.

1. Snapshot the failed state. Verify the backup with `sha256sum -c SHA256SUMS` inside this directory. Use your independent snapshot if any check fails.
2. Check `previous-directory` and both Panel versions. If the old tree has moved, set the failed tree aside and return the old directory to the original path. If the first rename never happened, the original is still there. The verified file archive is another way to restore into an empty directory. Preserve ownership.
3. Prefer a complete, consistent snapshot restore. For a manual recovery have the database administrator restore the SQL dump to a clean database with the matching grants. Check `database-name` before any restore. Use the matching `panel.env` as `.env` and keep APP_KEY intact. Restoring a database discards later changes.
4. Clear caches, restart the correct PHP-FPM and queue worker services and bring the restored Panel out of maintenance. Verify sign-in, nodes, jobs, eggs and API access before resuming traffic. The updater leaves the NGINX site unchanged.

A combined update runs Panel first. A later Wings error does not revert a successful Panel update. The Wings backup directory contains the previous binary and configuration.
