#!/bin/bash
# Puts a copy in the account's own files (backups/), to download it from the file manager.
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; f="$LP_ROW_ID"
valid_file "$f" && [[ "$f" == "$u"-* ]] && [ -f "$STORE/$u/$f" ] || { echo "Backup not found." >&2; exit 1; }
runuser -u "$u" -- mkdir -p "/home/$u/backups"
runuser -u "$u" -- tee "/home/$u/backups/$f" < "$STORE/$u/$f" >/dev/null || { runuser -u "$u" -- rm -f -- "/home/$u/backups/$f"; echo "Not enough space in your account for this copy." >&2; exit 1; }
echo "Copied to backups/$f in your files. Download it from the file manager; it counts in your disk space until you delete it."
