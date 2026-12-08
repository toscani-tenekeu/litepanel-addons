#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
n="$LP_ROW_ID"
[[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] && [ -f "$APPS/$LP_USER/$n" ] || { echo "This app is not yours." >&2; exit 1; }
systemctl disable --now "$(unit "$LP_USER" "$n")" >/dev/null 2>&1 || true
echo "$n is stopped. Start runs it again."
