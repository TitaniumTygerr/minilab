#!/bin/bash
# Formats and mounts the USB NVMe SSD, then creates the data directories.
# Run once as root on the Pi.
set -e

DEVICE="/dev/sda"        # check with `lsblk` that this is your SSD
PARTITION="${DEVICE}1"
MOUNT_POINT="/mnt/ssd"
FSTAB_ENTRY_COMMENT="# minilab NVMe SSD"

echo "=== 1. Detecting the disk ==="
lsblk "$DEVICE" || { echo "ERROR: $DEVICE not found. Check with lsblk."; exit 1; }

echo ""
echo "=== 2. Partitioning (GPT, single ext4 partition) ==="
echo "⚠️  WARNING: this ERASES all data on $DEVICE"
read -rp "Continue? (yes/no): " confirm
[[ "$confirm" == "yes" ]] || { echo "Cancelled."; exit 0; }

parted "$DEVICE" --script mklabel gpt
parted "$DEVICE" --script mkpart primary ext4 0% 100%
mkfs.ext4 -L minilab-ssd "$PARTITION"

echo ""
echo "=== 3. Permanent mount ==="
mkdir -p "$MOUNT_POINT"

UUID=$(blkid -s UUID -o value "$PARTITION")
echo "Detected UUID: $UUID"

if ! grep -q "$UUID" /etc/fstab; then
  echo "" >> /etc/fstab
  echo "$FSTAB_ENTRY_COMMENT" >> /etc/fstab
  echo "UUID=$UUID  $MOUNT_POINT  ext4  defaults,noatime  0  2" >> /etc/fstab
  echo "fstab entry added."
else
  echo "Already in fstab, skipping."
fi

mount -a

echo ""
echo "=== 4. Creating the directory tree ==="
mkdir -p \
  "$MOUNT_POINT/valheim" \
  "$MOUNT_POINT/valheim/backups" \
  "$MOUNT_POINT/valheim/server" \
  "$MOUNT_POINT/pihole/etc" \
  "$MOUNT_POINT/pihole/dnsmasq" \
  "$MOUNT_POINT/duckdns/config" \
  "$MOUNT_POINT/wireguard/config" \
  "$MOUNT_POINT/cobblemon" \
  "$MOUNT_POINT/zomboid/data" \
  "$MOUNT_POINT/zomboid/workshop" \
  "$MOUNT_POINT/mariadb/config" \
  "$MOUNT_POINT/gitea/data" \
  "$MOUNT_POINT/pingvin/data" \
  "$MOUNT_POINT/pingvin/images" \
  "$MOUNT_POINT/github-runner/work" \
  "$MOUNT_POINT/swag/config" \
  "$MOUNT_POINT/nextcloud/config" \
  "$MOUNT_POINT/nextcloud/data" \
  "$MOUNT_POINT/vaultwarden/data" \
  "$MOUNT_POINT/jellyfin/config" \
  "$MOUNT_POINT/jellyfin/cache" \
  "$MOUNT_POINT/uptime-kuma/data" \
  "$MOUNT_POINT/dockge/data" \
  "$MOUNT_POINT/dockge/stacks" \
  "$MOUNT_POINT/reboot" \
  "$MOUNT_POINT/backup-report" \
  "$MOUNT_POINT/backups"

# Containers run as uid 1000
chown -R 1000:1000 "$MOUNT_POINT"

echo ""
echo "=== ✅ SSD ready! Directory tree: ==="
tree "$MOUNT_POINT" 2>/dev/null || ls -la "$MOUNT_POINT"
