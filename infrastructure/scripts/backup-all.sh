#!/usr/bin/env bash
# The nightly job: both backups, a copy outside this server, then old ones removed.
# Photographs come second, so every one the database mentions is in the copy.
source "$(dirname "$0")/common.sh"
backup_settings
infrastructure/scripts/backup-db.sh
infrastructure/scripts/backup-images.sh

remote="$(setting BACKUP_REMOTE '')"
if [[ -n "$remote" ]]; then
  rsync -a --partial --include='*.enc' --include='*.sha256' --exclude='*' "$BACKUP_DIR/" "$remote/"
  echo "Copied to $remote"
else
  echo 'WARNING: BACKUP_REMOTE is not set. These backups are lost if this server is lost.' >&2
fi

# Reached only if everything above worked, so a failing job never deletes good copies.
find "$BACKUP_DIR" -maxdepth 1 -type f \( -name 'db-*.enc*' -o -name 'images-*.enc*' \) \
  -mtime "+$(setting BACKUP_KEEP_DAYS 14)" -delete
