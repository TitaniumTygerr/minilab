#!/bin/bash
# Initial setup of the host (64-bit Debian or Ubuntu Server).
# Run once as root after installing the OS.
set -e

MINILAB_USER="minilab"

echo "╔══════════════════════════════════════════════════╗"
echo "║         minilab setup — starting                 ║"
echo "╚══════════════════════════════════════════════════╝"

echo ""
echo "=== 1. Updating the system ==="
apt-get update && apt-get upgrade -y

echo ""
echo "=== 2. Installing base packages ==="
apt-get install -y \
    curl \
    git \
    tree \
    htop \
    ufw \
    fail2ban \
    python3-systemd \
    unattended-upgrades \
    ca-certificates \
    gnupg \
    smartmontools \
    nvme-cli

echo ""
echo "=== 3. Installing Docker ==="
if ! command -v docker &>/dev/null; then
  curl -fsSL https://get.docker.com | sh
  systemctl enable --now docker
  echo "Docker installed."
else
  echo "Docker already installed, skipping."
fi

if [ ! -f /etc/docker/daemon.json ]; then
  cat >/etc/docker/daemon.json <<'JSON'
{
  "log-driver": "json-file",
  "log-opts": { "max-size": "10m", "max-file": "3" }
}
JSON
  systemctl restart docker
  echo "Docker log rotation configured."
fi

echo ""
echo "=== 4. Setting up user $MINILAB_USER ==="
# Usually already created by the OS installer
if id "$MINILAB_USER" &>/dev/null; then
  echo "User $MINILAB_USER found."
else
  adduser --disabled-password --gecos "" "$MINILAB_USER"
  echo "User $MINILAB_USER created."
fi
usermod -aG docker "$MINILAB_USER"

echo ""
echo "=== 5. Configuring the UFW firewall ==="
ufw --force reset
ufw default deny incoming
ufw default allow outgoing

# SSH from the LAN only. VPN peers arrive through MiniGate, from its LAN IP.
ufw allow from 192.168.0.0/16 to any port 22 proto tcp

# Docker publishes the services' ports ahead of UFW: they answer on the LAN
# whatever these rules say, and never on the internet since the router only
# forwards WireGuard, to MiniGate.
ufw --force enable
echo "UFW configured."

echo ""
echo "=== 6. Enabling fail2ban ==="
# Debian logs SSH to the journal only, without /var/log/auth.log
cat >/etc/fail2ban/jail.d/minilab.local <<'JAIL'
[sshd]
backend = systemd
JAIL
systemctl enable fail2ban
systemctl restart fail2ban

echo ""
echo "=== 7. Automatic security updates ==="
dpkg-reconfigure --priority=low unattended-upgrades

echo ""
echo "=== 8. Tuning ==="
if ! grep -q "minilab optimizations" /etc/sysctl.conf; then
  cat >> /etc/sysctl.conf <<'SYSCTL'

# ── minilab optimizations ──
vm.dirty_ratio = 15
vm.dirty_background_ratio = 5
vm.swappiness = 10
SYSCTL
fi
sysctl -p

echo ""
echo "╔══════════════════════════════════════════════════╗"
echo "║  ✅  System setup done!                          ║"
echo "║  Next step: lsblk, then                          ║"
echo "║  ./scripts/setup-ssd.sh /dev/<data disk>         ║"
echo "╚══════════════════════════════════════════════════╝"
