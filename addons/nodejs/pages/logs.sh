#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
n="$LP_ROW_ID"
[ -f "$APPS/$LP_USER/$n" ] || { echo "This app is not yours." >&2; exit 1; }
journalctl -u "$(unit "$LP_USER" "$n")" -n 60 --no-pager -o cat 2>/dev/null | tail -60
