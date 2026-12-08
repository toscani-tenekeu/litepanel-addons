#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
n="$LP_ROW_ID"
[[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] && [ -f "$APPS/$LP_USER/$n" ] || { echo "This app is not yours." >&2; exit 1; }
start_build "$LP_USER" "$n"
build_word "$LP_USER" "$n" "$(wait_build "$LP_USER" "$n" 90)"
