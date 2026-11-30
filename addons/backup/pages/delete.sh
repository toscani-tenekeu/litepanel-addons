#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
valid_backup "$LP_ROW_ID" "$LP_USER" || { echo "This backup can't be deleted." >&2; exit 1; }
f="$STORE/$LP_USER/$LP_ROW_ID"
[ -f "$f" ] && rm -f -- "$f"
echo "Deleted."
