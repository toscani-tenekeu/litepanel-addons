#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; f="$LP_ROW_ID"
valid_file "$f" && [[ "$f" == "$u"-* ]] && [ -f "$STORE/$u/$f" ] || { echo "Backup not found." >&2; exit 1; }
case "${LP_INPUT_WHAT:-Everything}" in
  Everything) parts=all ;; Files) parts=files ;; Databases) parts=databases ;; Email) parts=mail ;; DNS) parts=dns ;;
  *) echo "Pick what to restore." >&2; exit 1 ;;
esac
item="${LP_INPUT_ITEM:-}"
if [ -n "$item" ] && [ "$parts" = all ]; then echo "To restore one folder, database or mailbox, pick its part too." >&2; exit 1; fi
[[ -z "$item" || "$item" =~ ^[A-Za-z0-9._/@\ -]{1,500}$ ]] && [[ "/$item/" != *"/../"* ]] || { echo "Invalid item." >&2; exit 1; }
background "lp-restore-$u" "$LP_ADDON_DIR/restore.sh" "$STORE/$u/$f" "$parts" "$item"
echo "Restoring ${item:-$parts} from $f in the background. What is in the backup replaces what is there now."
