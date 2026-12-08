#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
n="$LP_ROW_ID"
[[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] && [ -f "$WORKERS/$LP_USER/$n" ] || { echo "This worker is not yours." >&2; exit 1; }
journalctl -u "$(wunit "$LP_USER" "$n")" -n 80 --no-pager -o cat 2>/dev/null | tail -80
