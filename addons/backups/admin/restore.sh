#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
id="$LP_ROW_ID"
[[ "$id" =~ ^[a-z_][a-z0-9_]{0,15}/[a-z][a-z0-9]{0,15}-[0-9]{8}-[0-9]{6}\.tar\.gz$ ]] && [ -f "$STORE/$id" ] || { echo "Backup not found." >&2; exit 1; }
parent="${LP_INPUT_PARENT:-}"; only="${LP_INPUT_ONLY:-}"
[ -z "$parent" ] || valid_user "$parent" || { echo "Invalid reseller name." >&2; exit 1; }
[ -z "$only" ] || valid_user "$only" || { echo "Invalid account name." >&2; exit 1; }
background "lp-restore-$(echo "$id" | cut -d/ -f1 | tr -d _)" "$LP_ADDON_DIR/restore.sh" "$STORE/$id" all "" ${parent:+--parent "$parent"} ${only:+--only "$only"}
echo "Restoring in the background. Missing accounts are created again with their own passwords; what is in the backup replaces what is there now."
