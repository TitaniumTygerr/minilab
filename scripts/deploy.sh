#!/bin/bash
# Run by minilab-deploy@<service>.service when the GitHub runner writes a
# commit hash in /mnt/ssd/deploy/requests/<service>: fetches that commit in the
# service's own clone, rebuilds its image and recreates that service only.
#
# The runner never reaches Docker or the clone. All it can do is ask for a
# commit of main, and read the outcome in /mnt/ssd/deploy/results. Anything
# else it writes in requests/ is ignored: this script runs as root, so it only
# keeps a 40-character hex hash from there.
set -o pipefail
cd "$(dirname "$0")/.." || exit 1

DEPLOY_DIR=/mnt/ssd/deploy
service=$1
source_dir="$DEPLOY_DIR/sources/$service"
log="$DEPLOY_DIR/results/$service.log"
status="$DEPLOY_DIR/results/$service.status"

commit=$(head -c 40 "$DEPLOY_DIR/requests/$service")
[[ $commit =~ ^[0-9a-f]{40}$ ]] || { echo "Invalid deploy request for $service"; exit 1; }

deploy() {
  git -C "$source_dir" fetch --quiet origin main || return 1
  git -C "$source_dir" merge-base --is-ancestor "$commit" origin/main || { echo "$commit is not on main"; return 1; }
  git -C "$source_dir" checkout --quiet --force "$commit" || return 1
  docker compose up -d --build --no-deps "$service"
}

if deploy 2>&1 | tee "$log"; then
  docker image prune -f >/dev/null
  echo "$commit ok" >"$status"
else
  echo "$commit failed" >"$status"
  exit 1
fi
