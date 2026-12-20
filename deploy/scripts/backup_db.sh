#!/usr/bin/env bash
set -euo pipefail

DB_NAME="${1:-chronicles_etheria}"
BACKUP_DIR="${2:-/tmp/etheria_backups}"
RETENTION_DAYS="${RETENTION_DAYS:-14}"

mkdir -p "$BACKUP_DIR"
STAMP="$(date +%Y%m%d_%H%M%S)"
OUT_FILE="$BACKUP_DIR/${DB_NAME}_${STAMP}.sql"

pg_dump -h localhost -d "$DB_NAME" -F p -f "$OUT_FILE"
shasum -a 256 "$OUT_FILE" > "${OUT_FILE}.sha256"

find "$BACKUP_DIR" -name "${DB_NAME}_*.sql*" -mtime +"$RETENTION_DAYS" -delete
echo "Backup created and checksummed: $OUT_FILE"
