# Installing Panel

Choose **0** for Panel alone or **2** for Panel and Wings together. Use a fresh host. If you already have a Panel, use the [V1 migration](Upgrade-from-V1.md) or [update](Updates.md) guide.

1. [Open the menu](Getting-Started.md). Check the displayed Panel 2.x version and operating system.
2. Choose a database name and user. The installer creates them. Press Enter at the database password prompt to generate a password, or supply a unique one.
3. Choose your timezone, contact email and first administrator account. Save the administrator password privately.
4. Enter the hostname, for example `panel.example.com`, without a protocol or path. Review the firewall, HTTPS and telemetry choices.
5. Review the summary and confirm. Keep the terminal open until installation finishes.

## HTTPS

For automatic Let's Encrypt configuration, use a public hostname that points to this server. A literal IP address cannot use the installer's automatic certificate flow.

If you chose to provide your own certificate for `panel.example.com`, place the certificate at `/etc/ssl/panel.example.com.pem` and private key at `/etc/ssl/panel.example.com.key`. Substitute your actual hostname. Test the NGINX configuration before restarting it.

## Before adding game servers

Sign in as the first administrator, check the certificate and store a private off-host copy of `.env` including `APP_KEY` with the database backup. If you selected **2**, accept the Wings prompt when ready and [connect the node](Install-Wings.md).

---

[Automating · Installer wiki](Home.md) · [Menu](Getting-Started.md) · [Help](Support.md)
