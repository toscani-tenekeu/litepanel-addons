#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
n="$LP_ROW_ID"
[[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] && [ -f "$WORKERS/$LP_USER/$n" ] || { echo "This worker is not yours." >&2; exit 1; }
remove_worker "$LP_USER" "$n"
echo "Removed $n. Its files are still in your folder."
