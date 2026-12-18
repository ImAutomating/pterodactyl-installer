# Getting started

1. [Check the operating system and tools](Requirements.md). Use a disposable VM for a first run. For a live machine, take a snapshot and make sure you can restore it independently.
2. Decide which machine will host the Panel and which will run Wings. For HTTPS, prepare public hostnames that resolve to the right machine. Check both IPv4 and IPv6 records if present.
3. Review the [launcher](https://github.com/ImAutomating/pterodactyl-installer/blob/release-v2/cpanel/pterodactyl.sh) and [installer source](https://github.com/ImAutomating/pterodactyl-installer/tree/release-v2). The command runs downloaded code with administrator privileges.
4. On the target Linux host, open a root Bash shell and run the command below.

```bash
bash <(curl -fsSL https://automating.pw/pterodactyl.sh)
```

## Choose a task

For an empty server, choose **0** for [Panel](Install-Panel.md), **1** for [Wings](Install-Wings.md), or **2** for both. Option **2** looks up both releases first. It asks again before starting Wings, so you can stop after Panel.

For an existing installation, use **3** for [V1 readiness](Upgrade-from-V1.md) or **5** for [routine updates](Updates.md). Choose **10** to exit.

At a final yes/no confirmation, `yes` and `y` work in any capitalisation. Press Enter to decline. Other prompts may have defaults, so read each prompt before pressing Enter.

**If the menu never opens**, see [launcher errors](Troubleshooting.md). Avoid running two copies at once.

---

[Automating · Installer wiki](Home.md) · [Menu](Getting-Started.md) · [Help](Support.md)
