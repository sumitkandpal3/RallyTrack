#!/usr/bin/env bash
# Writes an encrypted copy of the database to BACKUP_DIR.
source "$(dirname "$0")/common.sh"
backup_settings
umask 077
mkdir -p "$BACKUP_DIR"
file="$BACKUP_DIR/db-$(date -u +%Y%m%dT%H%M%SZ).dump.enc"
trap 'rm -f "$file.part"' EXIT

compose exec -T db sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc' | encrypt > "$file.part"
mv "$file.part" "$file"
checksum < "$file" > "$file.sha256"
echo "Database backup: $file"
