#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
id="$LP_ROW_ID"
if [ "$id" = _running_panel ]; then systemctl stop lp-backup-panel lp-restore-panel 2>/dev/null || true; echo "Stopped."; exit 0; fi
[[ "$id" =~ ^[a-z_][a-z0-9_]{0,15}/[a-z][a-z0-9]{0,15}-[0-9]{8}-[0-9]{6}\.tar\.gz$ ]] && [ -f "$STORE/$id" ] || { echo "Backup not found." >&2; exit 1; }
rm -f -- "$STORE/$id" "$STORE/$id.json"
echo "Backup deleted."
