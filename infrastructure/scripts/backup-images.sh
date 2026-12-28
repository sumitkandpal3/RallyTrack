#!/usr/bin/env bash
# Writes an encrypted copy of all vehicle photographs to BACKUP_DIR.
source "$(dirname "$0")/common.sh"
backup_settings
umask 077
mkdir -p "$BACKUP_DIR"
file="$BACKUP_DIR/images-$(date -u +%Y%m%dT%H%M%SZ).tar.enc"
trap 'rm -f "$file.part"' EXIT

# Photographs are already compressed, so compressing again would gain nothing.
# Files are never rewritten; one deleted during the copy is not an error (exit 1).
compose exec -T api sh -c 'tar -C /data/uploads --exclude="*.part" -cf - . || [ $? -eq 1 ]' | encrypt > "$file.part"
mv "$file.part" "$file"
checksum < "$file" > "$file.sha256"
echo "Photograph backup: $file"
