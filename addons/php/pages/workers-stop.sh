#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
n="$LP_ROW_ID"
[ -f "$WORKERS/$LP_USER/$n" ] || { echo "This worker is not yours." >&2; exit 1; }
systemctl disable --now "$(wunit "$LP_USER" "$n")" >/dev/null 2>&1 || true
echo "$n is stopped. Start runs it again."
