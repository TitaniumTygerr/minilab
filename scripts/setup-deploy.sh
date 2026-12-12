#!/bin/bash
# Lets the GitHub runner deploy a service built from its own repo:
#   sudo ./scripts/setup-deploy.sh <service> <git-url>
# Clones the repo in /mnt/ssd/deploy/sources/<service>, which the compose
# service uses as its build context, then watches
# /mnt/ssd/deploy/requests/<service> and runs scripts/deploy.sh on each request.
# Run as root on the Pi, before adding the service to compose (idempotent).
#
# A private repo needs a read-only deploy key for root and its SSH URL.
set -e

[ $# -eq 2 ] || { echo "Usage: $0 <service> <git-url>"; exit 1; }
SERVICE=$1
GIT_URL=$2
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DEPLOY_DIR=/mnt/ssd/deploy

mkdir -p "$DEPLOY_DIR/requests" "$DEPLOY_DIR/results" "$DEPLOY_DIR/sources"
if [ ! -d "$DEPLOY_DIR/sources/$SERVICE/.git" ]; then
  echo "=== Cloning $GIT_URL ==="
  git clone --quiet "$GIT_URL" "$DEPLOY_DIR/sources/$SERVICE"
fi

echo "=== Writing minilab-deploy@ units (repo: $REPO_DIR) ==="
cat >/etc/systemd/system/minilab-deploy@.path <<EOF
[Unit]
Description=Deploy requests for %i

[Path]
PathModified=$DEPLOY_DIR/requests/%i

[Install]
WantedBy=paths.target
EOF

cat >/etc/systemd/system/minilab-deploy@.service <<EOF
[Unit]
Description=Deploy %i from its repo
Requires=docker.service
After=docker.service minilab.service
RequiresMountsFor=/mnt/ssd

[Service]
Type=oneshot
ExecStart=/bin/bash $REPO_DIR/scripts/deploy.sh %i
TimeoutStartSec=30min
EOF

systemctl daemon-reload
systemctl enable --now "minilab-deploy@$SERVICE.path"
echo "=== ✅ minilab-deploy@$SERVICE.path enabled ==="
