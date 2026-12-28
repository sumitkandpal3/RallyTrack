#!/usr/bin/env bash
# Replaces the database with a backup:  restore-db.sh backups/db-....dump.enc
source "$(dirname "$0")/common.sh"
backup_settings
file="${1:?Give the backup file}"
verify_backup "$file"
# Fully decrypt and check before touching anything.
decrypt "$file" | compose exec -T db pg_restore --list > /dev/null || die "The backup cannot be opened."
confirm_restore "This REPLACES the current RallyTrack database with $file."

compose stop api
# One transaction: if anything fails, the current data stays as it was.
decrypt "$file" | compose exec -T db sh -c \
  'pg_restore -U "$POSTGRES_USER" -d "$POSTGRES_DB" --clean --if-exists --no-owner --single-transaction --exit-on-error'
compose run --rm migrate
compose up -d --wait api
echo 'Database restored.'
