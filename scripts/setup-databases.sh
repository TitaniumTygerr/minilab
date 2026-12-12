#!/bin/bash
# Creates the services' MariaDB databases and users.
# Run on the Pi with the mariadb container up (idempotent).
set -euo pipefail
cd "$(dirname "$0")/.."

env_value() {
  local value
  value=$(grep -E "^$1=" .env | tail -n 1 | cut -d= -f2-)
  value="${value%\"}" && value="${value#\"}"
  value="${value%\'}" && value="${value#\'}"
  [ -n "$value" ] || { echo "ERROR: $1 empty or missing from .env" >&2; exit 1; }
  printf '%s' "$value"
}

sql=""
for db in gitea nextcloud vaultwarden uptime_kuma; do
  password=$(env_value "${db^^}_DB_PASSWORD")
  sql+="CREATE DATABASE IF NOT EXISTS \`$db\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '$db'@'%' IDENTIFIED BY '${password//\'/\'\'}';
GRANT ALL PRIVILEGES ON \`$db\`.* TO '$db'@'%';
"
done

docker exec -i mariadb sh -c 'export MYSQL_PWD="$MYSQL_ROOT_PASSWORD"; exec mariadb -uroot' <<<"$sql"
echo "✅ Databases ready: gitea, nextcloud, vaultwarden, uptime_kuma"
