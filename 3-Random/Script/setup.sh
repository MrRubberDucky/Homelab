#!/bin/bash
# shellcheck disable=SC1091
# shellcheck disable=SC2154
# for my own convenience, mostly for automating setup post-installation with cloud-init since it's unreliable.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
if [ -z "${I_WANT_PODMAN+x}" ]; then export I_WANT_PODMAN=0; fi
if [ -z "${I_WANT_STEAMCMD+x}" ]; then export I_WANT_STEAMCMD=0; fi
if [ "$(id -u)" -ne 0 ]; then
  echo "This script sets up your VM from scratch so it needs to be executed as root to write to protected directories."
  echo "Run me as root."
  exit 2
fi
# ### Config section
# Configuration file that gets modified during script usage
setup_cfg () {
cat <<Quack > "$1"
setup_stage_update=false
setup_stage_corepkgs=false
setup_stage_ssh=false
setup_stage_unattended=false
setup_stage_chronyd=false
setup_stage_services=false
setup_stage_harden=false
setup_stage_users=false
setup_stage_opt_podman=false
setup_stage_opt_steamcmd=false
setup_stage_final=false
Quack
}
# Pin apt packages so whole system does not get frankenstein'd
setup_apt_pinning_podman () {
tee /etc/apt/preferences.d/50-podman.pref >/dev/null <<'Quack'
Package: podman*
Pin: release o=obs://build.opensuse.org/home:alvistack/Debian_13
Pin-Priority: 900
        
Package: containers-common*
Pin: release o=obs://build.opensuse.org/home:alvistack/Debian_13
Pin-Priority: 900
        
Package: conmon*
Pin: release o=obs://build.opensuse.org/home:alvistack/Debian_13
Pin-Priority: 900
        
Package: crun*
Pin: release o=obs://build.opensuse.org/home:alvistack/Debian_13
Pin-Priority: 900
        
Package: runc*
Pin: release o=obs://build.opensuse.org/home:alvistack/Debian_13
Pin-Priority: 900
        
Package: netavark*
Pin: release o=obs://build.opensuse.org/home:alvistack/Debian_13
Pin-Priority: 900
        
Package: aardvark-dns*
Pin: release o=obs://build.opensuse.org/home:alvistack/Debian_13
Pin-Priority: 900
        
Package: passt*
Pin: release o=obs://build.opensuse.org/home:alvistack/Debian_13
Pin-Priority: 900
        
Package: slirp4netns*
Pin: release o=obs://build.opensuse.org/home:alvistack/Debian_13
Pin-Priority: 900
        
Package: fuse-overlayfs*
Pin: release o=obs://build.opensuse.org/home:alvistack/Debian_13
Pin-Priority: 900
        
Package: skopeo*
Pin: release o=obs://build.opensuse.org/home:alvistack/Debian_13
Pin-Priority: 900
        
Package: buildah*
Pin: release o=obs://build.opensuse.org/home:alvistack/Debian_13
Pin-Priority: 900
        
Package: containernetworking*
Pin: release o=obs://build.opensuse.org/home:alvistack/Debian_13
Pin-Priority: 900
        
Package: libpod*
Pin: release o=obs://build.opensuse.org/home:alvistack/Debian_13
Pin-Priority: 900
        
Package: containers-storage*
Pin: release o=obs://build.opensuse.org/home:alvistack/Debian_13
Pin-Priority: 900
Quack
# Block alvistack repository from updating the rest of the system
tee /etc/apt/preferences.d/99-block-alvistack.pref >/dev/null <<'Quack'
Package: *
Pin: release o=obs://build.opensuse.org/home:alvistack/Debian_13
Pin-Priority: -1
Quack
}
# Le hardened SSH config
setup_ssh_cfg () {
# Install the core configuration
tee /etc/ssh/sshd_config.d/30-mallardling.conf >/dev/null <<'Quack'
Protocol 2
TCPKeepAlive yes
AddressFamily inet
Port 22
AllowUsers ducky overseer
PubkeyAuthentication yes
AuthorizedKeysFile  .ssh/authorized_keys
AuthenticationMethods publickey
HostKey /etc/ssh/ssh_host_ed25519_key
SyslogFacility AUTH
LogLevel INFO
LoginGraceTime 2m
KbdInteractiveAuthentication no
ChallengeResponseAuthentication no
PasswordAuthentication no
PermitUserEnvironment no
PermitEmptyPasswords no
AllowAgentForwarding no
AllowTcpForwarding no
PermitRootLogin no
X11Forwarding no
PermitTunnel no
GatewayPorts no
StrictModes yes
MaxAuthTries 3
MaxSessions 3
PrintMotd no
PidFile /var/run/sshd.pid
Quack
# If container is LXC, modify to permit SSH on root user.
if [ "$1" == "lxc" ]; then
  sed -i "s/PermitRootLogin no/PermitRootLogin yes/" /etc/ssh/sshd_config.d/30-mallardling.conf
  # Every service inside LXCs runs as it's own user, however management is done from root user.
  sed -i "s/AllowUsers ducky overseer/AllowUsers root/" /etc/ssh/sshd_config.d/30-mallardling.conf
# Disable root shell otherwise so no sudo -i
elif [ "$1" != "lxc" ]; then
  chsh -s root /usr/sbin/nologin
  echo "No piping into sudo so do following at your nearest convenience if you care: visudo and add Defaults timestamp_timeout=120 at the end of the file" >> /root/visudo_later.txt
fi
}
# Sets unattended-upgrades to only do security updates.
setup_unattended_upgrades () {
rm /etc/apt/apt.conf.d/20auto-upgrades /etc/apt/apt.conf.d/50unattended-upgrades
tee /etc/apt/apt.conf.d/20auto-upgrades >/dev/null <<'Quack'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Download-Upgradeable-Packages "1";
APT::Periodic::AutocleanInterval "7";
APT::Periodic::Unattended-Upgrade "1";
Quack
tee /etc/apt/apt.conf.d/50unattended-upgrades >/dev/null <<'Quack'
Unattended-Upgrade::Origins-Pattern {
  "origin=Debian,codename=${distro_codename}-security";
  "origin=Debian,codename=${distro_codename}";
};
Unattended-Upgrade::AutoFixInterruptedDpkg "true";
Unattended-Upgrade::Remove-Unused-Kernel-Packages "true";
Unattended-Upgrade::Remove-New-Unused-Dependencies "true";
Unattended-Upgrade::Remove-Unused-Dependencies "false";
Unattended-Upgrade::Automatic-Reboot "true";
Unattended-Upgrade::Automatic-Reboot-Time "04:00";
Unattended-Upgrade::Automatic-Reboot-WithUsers "false";
Unattended-Upgrade::MinimalSteps "true";
Quack
systemctl enable unattended-upgrades
}
# chronyd NTS time configuration
setup_chronyd () {
tee /etc/chrony/sources.d/mallardling-nts.source >/dev/null <<'Quack'
server time.cloudflare.com iburst nts
server nts.netnod.se iburst nts
server ptbtime1.ptb.de iburst nts
server ptbtime2.ptb.de iburst nts
server ptbtime3.ptb.de iburst nts
Quack
}
setup_suid_sgid () {
rm /etc/subuid /etc/subgid
tee /etc/subuid /etc/subigd >/dev/null <<'Quack'
containers:100000000:1000000000
ducky:1100000000:100000
overseer:1101000000:1000000000
Quack
# Fix file permissions and set proper caps
chmod 0644 /etc/subuid /etc/subgid
chmod u-s /usr/bin/newuidmap /usr/bin/newgidmap
setcap cap_setuid=ep /usr/bin/newuidmap
setcap cap_setgid=ep /usr/bin/newgidmap
}
# See if user exists
user_exists () {
  grep -q "^$1:" <(getent passwd) && USER_EXISTS=true || USER_EXISTS=false
}
# ### Script helpers
install_if_missing() {
    # Enumerate the input as an array
    for pkg in "$@"; do
        # Query dpkg to see if this package exists on system
        if dpkg -s "$pkg" >/dev/null 2>&1; then
            echo "[PKG] $pkg already installed"
        else
            # If not, automatically install it but nothing extra the repo may recommend.
            apt-get install -y --no-install-recommends "$pkg"
        fi
    done
}
# Updates stages in the generated config file
set_flag () {
    # Flip any value back to true once they're done
    local key="$1"
    local file="$2"
    # grep the current key value and to see if it exists
    if grep -q "^$key=" "$file"; then
        # If it exists and is any value, set it to true
        sed -i "s/^$key=.*/$key=true/" "$file"
    else
        # If it's missing, just write the value directly to the config file
        echo "$key=true" >> "$file"
    fi
}
# ### Actual script
# Pull source to check if script is ran on intended distro + see if system is LXC container
source /etc/os-release
SYSTEMD_VIRT=$(systemd-detect-virt)
if [[ ! "$ID" = "debian" && "$VERSION_CODENAME" = "trixie" ]]; then
  echo "This can only be executed on Debian 13 (codenamed Trixie)"
fi
# Config file is a necessity as a lot of steps will query it to see if a value exists.
if [ ! -f "/root/.setup" ]; then
    setup_cfg "/root/.setup"
fi
# shellcheck source=/root/.setup
source "/root/.setup"
SYSTEMD_VIRT=$(systemd-detect-virt)
# Update the system before doing anything else
if [[ "$setup_stage_update" != "true" ]]; then
  apt-get update; apt-get upgrade -y
  set_flag setup_stage_update "/root/.setup"
fi
# Pull packages if they're missing
if [[ "$setup_stage_corepkgs" != "true" && "$SYSTEMD_VIRT" != "lxc" ]]; then
  install_if_missing qemu-guest-agent nftables chrony dbus-user-session unattended-upgrades nano
  set_flag setup_stage1 "/root/.setup"
# Install different set of packages for LXC install
elif [[ "$setup_stage_corepkgs" != "true" && "$SYSTEMD_VIRT" == "lxc" ]]; then
  install_if_missing unattended-upgrades nano
  set_flag setup_stage_corepkgs "/root/.setup"
fi
# Secure SSH config
if [[ "$setup_stage_ssh" != "true" ]]; then
    if [ ! -f "/etc/ssh/sshd_config.d/30-mallardling.conf" ]; then
        setup_ssh_cfg "${SYSTEMD_VIRT}"
        systemctl restart sshd
        set_flag setup_stage_ssh "/root/.setup"
    fi
fi
# Setup unattended upgrades
if [[ "$setup_stage_unattended" != "true" ]]; then
    setup_unattended_upgrades
    set_flag setup_stage_unattended "/root/.setup"
fi
# NTS time source instead of NTP but only if not running under LXC
if [[ "$setup_stage_chronyd" != "true" && "$SYSTEMD_VIRT" != "lxc" ]]; then
    if [ ! -f "/etc/chrony/sources.d/mallardling-nts.source" ]; then
        setup_chronyd
        set_flag setup_stage_chronyd "/root/.setup"
    fi
fi
# Enable some services but only if not running under LXC
if [[ "$setup_stage_services" != "true" && "$SYSTEMD_VIRT" != "lxc" ]]; then
    systemctl enable fstrim.timer
    systemctl enable chrony
    systemctl enable qemu-guest-agent
    set_flag setup_stage_services "/root/.setup"
fi
# I feel like doing this on LXC would be really pointless
if [[ "$setup_stage_harden" != "true" && "$SYSTEMD_VIRT" != "lxc" ]]; then
  cd /root; curl -fsSL https://github.com/ovh/debian-cis/releases/download/latest/cis-hardening.deb -o cis-hardening.deb
  dpkg -i ./cis-hardening.deb
  /opt/cis-hardening/bin/hardening.sh --set-hardening-level 2 --allow-unsupported-distribution &> /dev/null
  /opt/cis-hardening/bin/hardening.sh --apply --allow-unsupported-distribution &> /root/hardening_applied.txt
  /opt/cis-hardening/bin/hardening.sh --audit --allow-unsupported-distribution &> /root/harden_result.txt
  dpkg -r cis-hardening
  rm /root/cis-hardening.deb
  set_flag setup_stage_harden "/root/.setup"
fi
# Create users on normal VMs but not on LXCs
user_exists overseer
if [[ "$setup_stage_users" != "true" && "$USER_EXISTS" != "true" && "$SYSTEMD_VIRT" != "lxc" ]]; then
  useradd -m -s /bin/bash overseer
  loginctl enable-linger overseer
  mkdir -p /home/overseer/.ssh
  cp /home/ducky/.ssh/authorized_keys /home/overseer/.ssh
  chown overseer:overseer /home/overseer/.ssh
  chmod 0700 /home/overseer/.ssh
  chmod 0600 /home/overseer/.ssh/authorized_keys
  if [ ! -d "/srv/rootless" ]; then
    mkdir -p /srv/rootless
    chmod 0700 /srv/rootless
    chown -R overseer:overseer /srv/rootless
  fi
  setup_suid_sgid
  set_flag setup_stage_users "/root/.setup"
fi
# Optionally install Podman if user wants
if [[ "$setup_stage_opt_podman" != "true" && "${I_WANT_PODMAN}" == 1 ]]; then
  if [[ "$SYSTEMD_VIRT" != "lxc" ]]; then
    install_if_missing curl
    echo "Running Podman / Docker under LXC is not recommended. I won't stop you though!" > /root/LXC_Warning.txt
  fi
  # -f: --fail when no response body, -s: --silent, -S: --show-error, -L: --location follow redirects (response code 3XX)
  # Pull alvistack release key
  if [ ! -f "/usr/share/keyrings/home_alvistack.gpg" ]; then
    curl -fsSL https://download.opensuse.org/repositories/home:/alvistack/Debian_13/Release.key -o /usr/share/keyrings/home_alvistack.gpg
    chmod 644 /usr/share/keyrings/home_alvistack.gpg
  fi
  # See if list exists and if not then get it
  if [ ! -f "/etc/apt/sources.list.d/alvistack.list" ]; then
    echo "deb [signed-by=/usr/share/keyrings/home_alvistack.gpg] https://download.opensuse.org/repositories/home:/alvistack/Debian_13/ /" > /etc/apt/sources.list.d/alvistack.list
    chmod 644 /etc/apt/sources.list.d/alvistack.list
  fi
  # Moved check from being two in one to just being stacked since it looks a bit better xd
  if [ ! -f "/etc/apt/preferences.d/50-podman.pref" ]; then
    setup_apt_pinning_podman
  fi
  apt update
  install_if_missing podman buildah netavark aardvark-dns passt slirp4netns tini uidmap
  set_flag setup_stage_opt_podman "/root/.setup"
fi
# Optionally install SteamCMD if user wants
if [[ "$setup_stage_opt_steamcmd" != "true" ]] && [[ "$I_WANT_STEAMCMD" == "1" ]]; then
  install_if_missing gpg curl tar patch
  dpkg --add-architecture i386
  curl -fsSL https://dl.winehq.org/wine-builds/winehq.key | gpg --dearmor -o /etc/apt/keyrings/winehq-archive.key -
  wget -NP /etc/apt/sources.list.d/ https://dl.winehq.org/wine-builds/debian/dists/trixie/winehq-trixie.sources
  apt update; apt install --install-recommends -y lib32gcc-s1 lib32stdc++6 winehq-devel
  if [ ! -f "/srv/steamcmd/steamcmd.sh" ]; then
    apt update
    apt install --no-install-recommends -y lib32gcc-s1 lib32stdc++6
    mkdir -p /srv/steamcmd
    curl -sqL "https://steamcdn-a.akamaihd.net/client/installer/steamcmd_linux.tar.gz" | tar -xzv -C /srv/steamcmd
    cd /srv/steamcmd
    ./steamcmd.sh +quit
  fi
  # steamcmd is to be ran via steamrunner user
  user_exists steamrunner
  if [[ "$USER_EXISTS" == "false" ]]; then
    echo "[STM] Configuring SteamCMD user"
    useradd --system steamrunner
    chown -R steamrunner:stemrunner /srv/steamcmd
    loginctl enable-linger steamrunner
  fi
  apt purge gpg tar -y
  set_flag setup_stage_opt_steamcmd "/root/.setup"
fi
# yeet stuff
if [[ "$setup_stage_final" != "true" ]]; then
  apt autoremove -y
  apt autoclean -y
  set_flag setup_stage_final "/root/.setup"
  # Reboot system afterwards to kick all the changes into place
  reboot
else
  echo "You already set everything up silly."
  exit 0
fi
