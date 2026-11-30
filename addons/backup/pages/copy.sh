#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
valid_backup "$LP_ROW_ID" "$LP_USER" || { echo "Pick a finished backup." >&2; exit 1; }
# Streamed in as the account's own user, so it lands with the right owner.
runuser -u "$LP_USER" -- sh -c 'mkdir -p "$1/backups" && cat > "$1/backups/$2"' sh "/home/$LP_USER" "$LP_ROW_ID" < "$STORE/$LP_USER/$LP_ROW_ID"
echo "Copied to backups/$LP_ROW_ID in your files. Download it from the Files page."
