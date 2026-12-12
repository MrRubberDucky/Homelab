This section is basically me going

> "I want to have an auto-configured VM deployment but I'm fed up with cloud-init sanitizer fucking up stuff".

Barebones cloud-init that makes use of setup.sh to do all the configuration. cloud-init sanitizer is really aggressive and decimates random things off commands with no way to really tune it. Encoding the command as base64 also does nothing as cloud-init will decode it then sanitize it so you get a middle finger in your face either way.

> [!TIP]
> It can also run on LXCs now without cloud-init. Just pull the script, run it then do the rest after a reboot.

Yeah could learn to use Ansible or something similar instead of doing it like this but I don't wanna over-complicate things currently so it's how I do things around here. I started my self-hosting adventure by writing Dockerfiles so this is gonna be the most comfortable way to deploy stuff for me. It's also a exercise as I learn how to use some CLI utilities better but I would be lying if an LLM didn't help me with how grep works (mostly that `grep -q` exists and how I can use it to change key config values along with using the same trick to see if user exists from output)

99% of it is my own knowledge and  research since it's really just shell commands and bash tricks. if; else blocks get abused a lot here to do sanity checks and prevent overwriting prior modifications. I've recently learned functions so I've been making bigger use of them to make the actual script far more readable than if I were to do it without them and also that I can redirect output from commands to a file. Although to be fair I should've just checked grep manual instead of resorting to clanker. I've been really getting my brain fried with this bullshit enough that I find myself unconsciously reaching for it instead of figuring out the solution myself or just searching better.

it's capable of setting up Debian 13 running on both under VM and LXCs. Some deployment types have different considerations ex. LXC has less packages installed.

If you're wondering what it does, just see setup.sh... or if you're lazy then just read this:

- Majority of the start is defining helper functions that write configuration files to specific locations or help with something
- Checks your distro by sourcing `/etc/os-release` and saves the value of `systemd-detect-virt` into `SYSTEMD_VIRT` variable
- Creates a configuration file in `/root/.setup` to remember previously done steps and prevent them from running again when re-ran
- Triggers apt update and apt upgrade to update repositories and then the system in one go
- Installs following package if you're not in an LXC container: qemu-guest-agent nftables chrony dbus-user-session unattended-upgrades nano
- Installs following package if you're in an LXC container: unattended-upgrades nano
- Drops a pre-hardened SSH configuration inside `/etc/ssh/sshd_config.d/30-mallardling` that only permits users `ducky overseer` to SSH and enforces key-only authorization
- If you're in a LXC, this SSH step additionally modifies the hardened SSH snippet to re-enable RootLogin and modifies AllowUsers to only include root
- Sets up unattended-upgrades to only pull security updates and enables unattended-upgrade service to start on next boot
- Non-LXC deployments have chrony be configured to use NTS sources instead of NTP (this is however incomplete as I forgot to include one config in the script yet)
- Non-LXC deployments have fstrim.timer chrony and qemu-user-agent services be enabled on boot
- Non-LXC deployments download and install OVHcloud's cis-hardening script which gets ran and applies level 2 hardening level
- Non-LXC deployments create a rootless user with no sudo access overseer and configures it's SSH keys & home directory along with it's own storage in /srv/rootless
- Optionally you can do `export I_WANT_PODMAN=1` before running the script to have it install latest Podman from alvistack repository (this also does apt pinning to prevent frankenstein installs)
- Similarly to above, you can do `export I_WANT_STEAMCMD=1` to have script install and configure steamcmd. This will add a new user to your system called `steamrunner` who owns the steamcmd directory and should be used to run steamcmd commands.
- To finalize everything, script runs apt autoremove -y, apt autoclean -y, sets final config flag and reboots

## Credits

Cool resources that I've used while throwing this up. Some were searched up right now so I can see them later and learn stuff better instead of relying on external assistance.

- https://stackoverflow.com/questions/6207573/how-to-append-output-to-the-end-of-a-text-file
- https://stackoverflow.com/questions/3601515/how-to-check-if-a-variable-is-set
- https://unix.stackexchange.com/questions/576918/bash-script-how-use-a-variable-in-grep
- https://unix.stackexchange.com/questions/214764/grep-for-a-string-in-file-without-using-pipe
- https://stackoverflow.com/questions/14810684/check-whether-a-user-exists
- https://stackoverflow.com/questions/625571/how-to-redirect-a-output-of-a-command-to-two-files
- https://stackoverflow.com/questions/2840187/how-to-pipe-the-output-of-a-command-to-file-on-linux
- https://askubuntu.com/questions/9/how-do-i-enable-automatic-updates
- https://stackoverflow.com/questions/15230020/how-to-use-sed-to-replace-a-string-in-a-file-with-a-shell-variable
- https://superuser.com/questions/1421868/identify-host-of-lxc-containers-when-connecting-via-ssh
- https://stackoverflow.com/questions/20010199/how-to-determine-if-a-process-runs-inside-lxc-docker (more methods)
- https://www.gnu.org/software/bash/manual/html_node/The-Set-Builtin.html
- https://www.man7.org/linux/man-pages/man1/grep.1.html
- https://www.man7.org/linux/man-pages/man1/tee.1.html (least helpful manual, even fucking wikipedia wrote more lmao)
- https://en.wikipedia.org/wiki/Tee_(command)
- https://shellcheck.net
