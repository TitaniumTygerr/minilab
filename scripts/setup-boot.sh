#!/bin/bash
# Installs minilab.service, which starts the stack with docker compose at boot.
# Run as root once .env is filled (idempotent).
#
# Without it, dockerd restarts containers on its own (unless-stopped), in no
# order and ignoring depends_on/healthchecks: an app can start before the
# database it needs. ExecStop runs `compose stop`, so dockerd leaves the
# containers alone at boot and ExecStart brings up the default services in order.
# After a power cut ExecStop never ran: dockerd restarts everything in no
# order, and the `up -d` that follows restarts what failed. Docker itself waits
# for /mnt/ssd, so that it never restarts them on an empty mount point.
set -e

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
UNIT_FILE="/etc/systemd/system/minilab.service"
DOCKER_DROPIN="/etc/systemd/system/docker.service.d/minilab-mounts.conf"
DOCKER_BIN="$(command -v docker)"

[ -f "$REPO_DIR/.env" ] || { echo "ERROR: $REPO_DIR/.env not found."; exit 1; }
(cd "$REPO_DIR" && "$DOCKER_BIN" compose config -q) || { echo "ERROR: invalid compose config."; exit 1; }
mountpoint -q /mnt/ssd || { echo "ERROR: /mnt/ssd is not mounted, run setup-ssd.sh first."; exit 1; }

echo "=== Writing $DOCKER_DROPIN ==="
mkdir -p "$(dirname "$DOCKER_DROPIN")"
cat >"$DOCKER_DROPIN" <<'EOF'
[Unit]
RequiresMountsFor=/mnt/ssd
EOF

echo "=== Writing $UNIT_FILE (repo: $REPO_DIR) ==="
cat >"$UNIT_FILE" <<EOF
[Unit]
Description=minilab (docker compose)
Requires=docker.service
After=docker.service network-online.target
Wants=network-online.target
RequiresMountsFor=/mnt/ssd

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=$REPO_DIR
ExecStart=$DOCKER_BIN compose up -d
ExecStartPost=-/bin/bash $REPO_DIR/scripts/boot-update.sh
ExecStop=$DOCKER_BIN compose --profile "*" stop --timeout 120
Restart=on-failure
RestartSec=30
TimeoutStartSec=30min
TimeoutStopSec=10min

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now minilab.service
echo "=== ✅ minilab.service enabled ==="
systemctl --no-pager status minilab.service | head -n 5
