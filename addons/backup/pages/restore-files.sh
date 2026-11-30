#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
valid_backup "$LP_ROW_ID" "$LP_USER" || { echo "Pick a finished backup." >&2; exit 1; }
background "lp-restore-$LP_USER" "$LP_ADDON_DIR/restore.sh" "$LP_USER" "$LP_ROW_ID" files
echo "Restoring your files in the background."
