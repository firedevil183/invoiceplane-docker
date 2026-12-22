#!/usr/bin/env bash
set -euo pipefail

BACKUP_DIR="./backups"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
CONTAINER="invoiceplane-db"
DB_NAME="${DB_NAME:-invoiceplane}"
DB_USER="${DB_USER:-invoiceplane}"
DB_PASSWORD="${DB_PASSWORD:-invoiceplane}"

mkdir -p "$BACKUP_DIR"

echo "🗄️  Backup starts for database '$DB_NAME'..."

docker exec "$CONTAINER" mariadb-dump \
  --user="$DB_USER" \
  --password="$DB_PASSWORD" \
  --single-transaction \
  --routines \
  --triggers \
  --databases "$DB_NAME" \
  | gzip > "$BACKUP_DIR/backup_${TIMESTAMP}.sql.gz"

echo "✅ Backup saved to $BACKUP_DIR/backup_${TIMESTAMP}.sql.gz"

# Keep only last 7 backups
ls -t "$BACKUP_DIR"/backup_*.sql.gz 2>/dev/null | tail -n +8 | xargs -r rm

echo "🧹 Old backups cleaned (kept last 7)"
