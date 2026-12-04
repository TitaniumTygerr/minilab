#!/bin/bash
# Initial setup of the Pi (64-bit Debian-based OS: Ubuntu Server, Raspberry Pi OS…).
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
# No extra kernel modules package: WireGuard is built into the RPi OS kernel
apt-get install -y \
    curl \
    git \
    tree \
    htop \
    ufw \
    fail2ban \
    unattended-upgrades \
    ca-certificates \
    gnupg

echo ""
echo "=== 3. Installing Docker ==="
if ! command -v docker &>/dev/null; then
  curl -fsSL https://get.docker.com | sh
  systemctl enable --now docker
  echo "Docker installed."
else
  echo "Docker already installed, skipping."
fi

echo ""
echo "=== 4. Setting up user $MINILAB_USER ==="
# Usually already created by Raspberry Pi Imager
if id "$MINILAB_USER" &>/dev/null; then
  echo "User $MINILAB_USER found (created by the Imager)."
else
  adduser --disabled-password --gecos "" "$MINILAB_USER"
  echo "User $MINILAB_USER created."
fi
usermod -aG docker "$MINILAB_USER"

# sudo limited to shutdown
if [ ! -f /etc/sudoers.d/minilab-shutdown ]; then
  echo "$MINILAB_USER ALL=(ALL) NOPASSWD: /sbin/shutdown" \
    > /etc/sudoers.d/minilab-shutdown
  chmod 0440 /etc/sudoers.d/minilab-shutdown
  echo "Shutdown permission granted to $MINILAB_USER."
fi

echo ""
echo "=== 5. Configuring the UFW firewall ==="
ufw --force reset
ufw default deny incoming
ufw default allow outgoing

# SSH from LAN and VPN only
ufw allow from 192.168.0.0/16 to any port 22 proto tcp
ufw allow from 10.0.0.0/8    to any port 22 proto tcp

# WireGuard: the only port open to the internet
ufw allow 51820/udp

# Pi-hole and the game servers publish no host ports: they're only reachable
# by VPN peers, through Docker routing or wireguard's network namespace.
ufw --force enable
echo "UFW configured."

echo ""
echo "=== 6. Enabling fail2ban ==="
systemctl enable --now fail2ban

echo ""
echo "=== 7. Automatic security updates ==="
dpkg-reconfigure --priority=low unattended-upgrades

echo ""
echo "=== 8. Tuning + IP forwarding ==="
if ! grep -q "minilab optimizations" /etc/sysctl.conf; then
  cat >> /etc/sysctl.conf <<'SYSCTL'

# ── minilab optimizations ──
vm.dirty_ratio = 15
vm.dirty_background_ratio = 5
vm.swappiness = 10
# IP forwarding (WireGuard + Pi-hole DNS relay)
net.ipv4.ip_forward = 1
net.ipv6.conf.all.forwarding = 1
SYSCTL
fi
sysctl -p
echo wireguard >/etc/modules-load.d/wireguard.conf
modprobe wireguard

echo ""
echo "=== 9. Booting from the SSD (optional, recommended) ==="
echo "  To boot the OS from the SSD instead of the SD card:"
echo "  sudo raspi-config → Advanced Options → Boot Order → USB Boot"
echo "  (requires a reboot and re-flashing the SSD with RPi OS Lite)"
echo "  For this project, SD card for the OS + SSD for data is enough."

echo ""
echo "╔══════════════════════════════════════════════════╗"
echo "║  ✅  System setup done!                          ║"
echo "║  Next step: ./scripts/setup-ssd.sh               ║"
echo "╚══════════════════════════════════════════════════╝"
