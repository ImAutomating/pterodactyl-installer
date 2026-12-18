# Installing and connecting Wings

Use **1** on each new node, or continue from **2** after Panel finishes. The installer installs Docker and Wings and enables the systemd unit. You still need to connect the node to the Panel before starting Wings.

1. [Open the menu](Getting-Started.md) on the node. Check the selected Wings 1.x release and CPU architecture.
2. Review the firewall and optional database host settings. If you only need Wings, you can decline the database host. For automatic HTTPS use a hostname that resolves to this node.
3. Confirm installation. In the Panel administration area, create or select the node and open its **Configuration** tab. Check that its hostname, scheme and ports match the node.
4. Copy that node's configuration to `/etc/pterodactyl/config.yml`, or use the Panel's auto-deploy option. Keep the configuration and deployment token private.
5. On the newly configured node, run `sudo wings` in the foreground. Check the startup output. If it starts cleanly, stop the foreground process with Ctrl+C, then run `sudo systemctl start wings`.
6. Check `systemctl is-active wings` and confirm that the Panel shows the node as reachable. Assign an allocation and try a disposable server before moving workloads.

If the node stays offline, check the configured Wings API and SFTP ports, normally **8080** and **2022**, against both the host firewall and provider firewall. Check game allocations separately.

[Official Wings configuration guide](https://docs.pterodactyl.io/v2/wings/installing#configuring-wings) · [Troubleshooting](Troubleshooting.md)

---

[Automating · Installer wiki](Home.md) · [Menu](Getting-Started.md) · [Help](Support.md)
