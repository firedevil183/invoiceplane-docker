#!/usr/bin/env bash
set -euo pipefail

# Optional: .env im selben Verzeichnis oder Elternverzeichnis laden, falls vorhanden
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -f "$SCRIPT_DIR/../.env" ]; then
  set -a
  # shellcheck source=/dev/null
  source "$SCRIPT_DIR/../.env"
  set +a
elif [ -f ".env" ]; then
  set -a
  # shellcheck source=/dev/null
  source ".env"
  set +a
fi

BACKUP_DIR="${BACKUP_DIR:-./backups}"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
CONTAINER="${DB_CONTAINER:-invoiceplane-db}"
DB_NAME="${DB_NAME:-invoiceplane}"
DB_USER="${DB_USER:-invoiceplane}"
DB_PASSWORD="${DB_PASSWORD:-invoiceplane}"
BACKUP_FILE="$BACKUP_DIR/backup_${TIMESTAMP}.sql.gz"

mkdir -p "$BACKUP_DIR"

# Unvollständige Backup-Datei automatisch löschen, falls der Dump fehlschlägt
cleanup_on_error() {
  rm -f "$BACKUP_FILE"
  echo "❌ Backup failed! Incomplete file removed." >&2
}
trap cleanup_on_error ERR

echo "🗄️  Backup starts for database '$DB_NAME'..."

docker exec -e MYSQL_PWD="$DB_PASSWORD" "$CONTAINER" mariadb-dump \
  --user="$DB_USER" \
  --single-transaction \
  --routines \
  --triggers \
  --databases "$DB_NAME" \
  | gzip > "$BACKUP_FILE"

# Error-Trap wieder deaktivieren, sobald der Dump erfolgreich durchgelaufen ist
trap - ERR

echo "✅ Backup saved to $BACKUP_FILE"

# Keep only last 7 backups
ls -t "$BACKUP_DIR"/backup_*.sql.gz 2>/dev/null | tail -n +8 | xargs -r rm

echo "🧹 Old backups cleaned (kept last 7)"
