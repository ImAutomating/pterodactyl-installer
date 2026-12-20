# Recovering a native V1 Panel

Keep this file and the entire private backup directory on the server. Protect copies as credentials. Your database and matching APP_KEY belong together.

## Before migration

A staging failure leaves V1 online. If backup or NGINX validation fails after entering maintenance, the installer attempts to restore the previous site and bring V1 back up. Check the site, worker and logs. A power cut or SIGKILL bypasses cleanup. Do not use an incomplete dump.

## If migration or switchover failed

Keep external traffic and billing jobs paused. Record the private backup path printed by the installer. The staged folder is a hidden sibling of the live Panel. Do not rerun the installer, generate a key, seed the database or use migrate:rollback.

1. Stop pteroq. Put the live Panel in maintenance if it is running. Save a snapshot of the failed state first. Check whether /var/www/pterodactyl-1.x exists and inspect config/app.php in each tree. A failed second rename can leave the live path absent.
2. In the backup directory, run `sha256sum -c SHA256SUMS`. If any file fails, use your independent snapshot. Verify the database in `database-name` against the saved environment. Keep secrets out of tickets.
3. Prefer restoring the full pre-upgrade snapshot. For a manual restore, move the failed V2 tree aside and put the retained V1 tree back at /var/www/pterodactyl. If the first rename never happened, V1 is still there. The verified panel.tar.gz is an alternative for an empty target. Preserve ownership and use the original panel.env as .env.
4. Restore panel.sql into a clean, empty database matching the old settings and grants. Overwriting live data loses all changes made after backup. Have the database administrator verify the target first. Never import over a partially migrated schema.
5. Restore nginx.conf to /etc/nginx/sites-available/pterodactyl.conf. Run `nginx -t` before reloading NGINX. In the restored Panel, run `php artisan optimize:clear` as www-data, restart the matching PHP-FPM service and start pteroq. Run `php artisan up` as www-data. Check login, nodes, API access, queues, schedules and server state before allowing traffic.
6. Reconcile any changes made outside the Panel since backup, including Wings files, remote database passwords and billing. Keep the old files and backup until checks pass.

[Official upgrade and recovery guide](https://docs.pterodactyl.io/v2/upgrading/upgrading-from-v1#rolling-back)
