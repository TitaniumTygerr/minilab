#!/bin/bash
# Daily backup of minilab data, 4am cron in its own container (see Dockerfile).
# No `set -e`: best effort, one broken service mustn't block the others.

BACKUP_ROOT="/mnt/ssd/backups"
DATE=$(date +%Y-%m-%d_%H-%M)
KEEP=5
TMP_DIR="$BACKUP_ROOT/.tmp"
REPORT_DIR="/mnt/ssd/backup-report"
REPORT_FILE="$REPORT_DIR/last-run.log"
REPORT_TMP="$REPORT_FILE.tmp"

log() {
  echo "[backup] $*"
}

# Report read by minilab-helper-v2 for its summary DM: one `service:status`
# line per target, status in ok|skip|missing|fail. Built in a temp file and
# moved atomically at the end so the bot never reads a partial report.
report() {
  echo "$1:$2" >>"$REPORT_TMP"
}

# Drops the new archive if identical to the latest one, otherwise keeps it
# and prunes to the $keep most recent.
commit_backup() {
  local service="$1" tmp_file="$2" ext="$3" keep="${4:-$KEEP}"
  local dest_dir="$BACKUP_ROOT/$service"
  mkdir -p "$dest_dir"

  local latest
  latest=$(ls -1t "$dest_dir"/*."$ext" 2>/dev/null | head -n 1)

  if [ -n "$latest" ] && [ "$(sha256sum "$tmp_file" | cut -d' ' -f1)" = "$(sha256sum "$latest" | cut -d' ' -f1)" ]; then
    log "$service: unchanged, skipped"
    report "$service" "skip"
    rm -f "$tmp_file"
    return
  fi

  mv "$tmp_file" "$dest_dir/$DATE.$ext"
  log "$service: new backup -> $dest_dir/$DATE.$ext"
  report "$service" "ok"

  ls -1t "$dest_dir"/*."$ext" 2>/dev/null | tail -n +$((keep + 1)) | xargs -r rm --
}

backup_files() {
  local service="$1" src="$2" keep="${3:-$KEEP}"
  if [ ! -d "$src" ]; then
    log "$service: $src not found, skipped"
    report "$service" "missing"
    return
  fi

  local tmp="$TMP_DIR/$service.tar.gz"
  if ! tar czf "$tmp" -C "$(dirname "$src")" "$(basename "$src")" 2>/dev/null; then
    log "$service: archiving failed"
    report "$service" "fail"
    rm -f "$tmp"
    return
  fi

  commit_backup "$service" "$tmp" "tar.gz" "$keep"
}

mkdir -p "$BACKUP_ROOT" "$TMP_DIR" "$REPORT_DIR"
date +%s >"$REPORT_TMP"

log "── $(date) ──"

# ── File-based services ──────────────────────────────────────────────────────
backup_files valheim /mnt/ssd/valheim/worlds_local
backup_files cobblemon /mnt/ssd/cobblemon
backup_files zomboid /mnt/ssd/zomboid
backup_files gitea /mnt/ssd/gitea/data
backup_files pingvin-data /mnt/ssd/pingvin/data
backup_files pingvin-images /mnt/ssd/pingvin/images
backup_files wireguard /mnt/ssd/wireguard/config
backup_files duckdns /mnt/ssd/duckdns/config
backup_files swag /mnt/ssd/swag/config
backup_files nextcloud-config /mnt/ssd/nextcloud/config
backup_files nextcloud-data /mnt/ssd/nextcloud/data 1
backup_files vaultwarden /mnt/ssd/vaultwarden/data
backup_files jellyfin /mnt/ssd/jellyfin/config
backup_files uptime-kuma /mnt/ssd/uptime-kuma/data
backup_files dockge /mnt/ssd/dockge

# ── Pi-hole ──────────────────────────────────────────────────────────────────
log "pihole…"
backup_files pihole /mnt/ssd/pihole/etc

# ── MariaDB: SQL dump, never a hot copy of live data files ───────────────────
log "mariadb…"
TMP_MARIADB_RAW="$TMP_DIR/mariadb.sql"
TMP_MARIADB="$TMP_DIR/mariadb.sql.gz"

if ! timeout 5 bash -c '>/dev/tcp/mariadb/3306' 2>/dev/null; then
  log "mariadb: container down, skipped"
  report mariadb "missing"
elif MYSQL_PWD="$MARIADB_ROOT_PASSWORD" mariadb-dump -h mariadb --all-databases -uroot \
  >"$TMP_MARIADB_RAW" 2>/dev/null && [ -s "$TMP_MARIADB_RAW" ]; then
  gzip -c "$TMP_MARIADB_RAW" >"$TMP_MARIADB"
  commit_backup mariadb "$TMP_MARIADB" "sql.gz"
else
  log "mariadb: dump failed"
  report mariadb "fail"
  rm -f "$TMP_MARIADB"
fi
rm -f "$TMP_MARIADB_RAW"

mv "$REPORT_TMP" "$REPORT_FILE"

log "✅ Done — $(date)"
