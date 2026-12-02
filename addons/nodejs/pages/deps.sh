#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
n="$LP_ROW_ID"
[ -f "$APPS/$LP_USER/$n" ] || { echo "This app is not yours." >&2; exit 1; }
install_deps "$LP_USER" "$n"
systemctl restart "$(unit "$LP_USER" "$n")" || true
echo "Dependencies installed; $n restarted."
