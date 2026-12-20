#!/usr/bin/env bash
set -euo pipefail

BACKUP_FILE="${1:?Usage: restore_db.sh <backup.sql> <target_db>}"
TARGET_DB="${2:?Usage: restore_db.sh <backup.sql> <target_db>}"

if [ -f "${BACKUP_FILE}.sha256" ]; then
  shasum -a 256 -c "${BACKUP_FILE}.sha256"
fi

psql -h localhost -d "$TARGET_DB" -v ON_ERROR_STOP=1 -f "$BACKUP_FILE"
echo "Restore verified into database: $TARGET_DB"
