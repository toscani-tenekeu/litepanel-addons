#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; f="$LP_ROW_ID"
if [ "$f" = _running ]; then
  systemctl stop "lp-backup-$u" "lp-restore-$u" 2>/dev/null || true
  echo "Stopped."; exit 0
fi
valid_file "$f" && [[ "$f" == "$u"-* ]] && [ -f "$STORE/$u/$f" ] || { echo "Backup not found." >&2; exit 1; }
rm -f -- "$STORE/$u/$f" "$STORE/$u/$f.json"
echo "Backup deleted."
