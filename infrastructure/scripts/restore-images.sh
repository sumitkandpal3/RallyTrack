#!/usr/bin/env bash
# Adds the photographs from a backup:  restore-images.sh backups/images-....tar.enc
# Photographs that are on the server now are kept.
source "$(dirname "$0")/common.sh"
backup_settings
file="${1:?Give the backup file}"
verify_backup "$file"
decrypt "$file" | tar -tf - > /dev/null || die "The backup cannot be opened."
confirm_restore "This restores all photographs in $file."

decrypt "$file" | compose exec -T api tar -C /data/uploads -xf -
echo 'Photographs restored.'
