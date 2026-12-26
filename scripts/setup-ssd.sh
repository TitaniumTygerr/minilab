#!/bin/bash
# Formats and mounts the data SSD, then creates the data directories.
# Takes a whole data disk, or the data partition left on the system disk.
# Run once as root: sudo ./scripts/setup-ssd.sh /dev/<data disk or partition>
set -e

[ $# -eq 1 ] || { echo "Usage: $0 /dev/<data disk or partition> (see lsblk)"; exit 1; }
DEVICE=$(readlink -f "$1")
MOUNT_POINT="/mnt/ssd"
FSTAB_ENTRY_COMMENT="# minilab data SSD"

if [ "$(lsblk -dnro TYPE "$DEVICE" 2>/dev/null)" = "part" ]; then
  PARTITION="$DEVICE"
else
  case "$DEVICE" in
    /dev/nvme*) PARTITION="${DEVICE}p1" ;;
    *) PARTITION="${DEVICE}1" ;;
  esac
fi

echo "=== 1. Detecting the disk ==="
lsblk "$DEVICE" || { echo "ERROR: $DEVICE not found. Check with lsblk."; exit 1; }
if lsblk -nro MOUNTPOINT "$DEVICE" | grep -q .; then
  echo "ERROR: $DEVICE is in use (the system disk?)."
  exit 1
fi

echo ""
echo "=== 2. Formatting (ext4) ==="
echo "⚠️  WARNING: this ERASES all data on $DEVICE"
read -rp "Continue? (yes/no): " confirm
[[ "$confirm" == "yes" ]] || { echo "Cancelled."; exit 0; }

if [ "$PARTITION" != "$DEVICE" ]; then
  parted "$DEVICE" --script mklabel gpt
  parted "$DEVICE" --script mkpart primary ext4 0% 100%
  udevadm settle
fi
mkfs.ext4 -m 1 -L minilab-ssd "$PARTITION"

echo ""
echo "=== 3. Permanent mount ==="
mkdir -p "$MOUNT_POINT"
# Immutable while unmounted: if the SSD is missing, nothing can fill the system disk in its place
chattr +i "$MOUNT_POINT"

UUID=$(blkid -s UUID -o value "$PARTITION")
echo "Detected UUID: $UUID"

if ! grep -q "$UUID" /etc/fstab; then
  echo "" >> /etc/fstab
  echo "$FSTAB_ENTRY_COMMENT" >> /etc/fstab
  echo "UUID=$UUID  $MOUNT_POINT  ext4  defaults,noatime,nofail,x-systemd.device-timeout=30s  0  2" >> /etc/fstab
  echo "fstab entry added."
else
  echo "Already in fstab, skipping."
fi

systemctl daemon-reload
mount -a

echo ""
echo "=== 4. Creating the directory tree ==="
mkdir -p \
  "$MOUNT_POINT/valheim" \
  "$MOUNT_POINT/valheim/backups" \
  "$MOUNT_POINT/valheim/server" \
  "$MOUNT_POINT/cobblemon" \
  "$MOUNT_POINT/zomboid/data" \
  "$MOUNT_POINT/zomboid/server" \
  "$MOUNT_POINT/core-keeper/data" \
  "$MOUNT_POINT/core-keeper/server" \
  "$MOUNT_POINT/enshrouded" \
  "$MOUNT_POINT/mariadb/config" \
  "$MOUNT_POINT/gitea/data" \
  "$MOUNT_POINT/pingvin/data" \
  "$MOUNT_POINT/pingvin/images" \
  "$MOUNT_POINT/github-runner/work" \
  "$MOUNT_POINT/nextcloud/config" \
  "$MOUNT_POINT/nextcloud/data" \
  "$MOUNT_POINT/vaultwarden/data" \
  "$MOUNT_POINT/jellyfin/config" \
  "$MOUNT_POINT/jellyfin/cache" \
  "$MOUNT_POINT/reboot" \
  "$MOUNT_POINT/backup-report" \
  "$MOUNT_POINT/backups"

# Containers run as uid 1000
chown -R 1000:1000 "$MOUNT_POINT"

echo ""
echo "=== ✅ SSD ready! Directory tree: ==="
tree "$MOUNT_POINT" 2>/dev/null || ls -la "$MOUNT_POINT"
