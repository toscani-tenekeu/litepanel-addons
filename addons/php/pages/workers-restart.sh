#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
n="$LP_ROW_ID"
[[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] && [ -f "$WORKERS/$LP_USER/$n" ] || { echo "This worker is not yours." >&2; exit 1; }
write_worker_unit "$LP_USER" "$n"
systemctl enable "$(wunit "$LP_USER" "$n")" >/dev/null 2>&1
systemctl restart "$(wunit "$LP_USER" "$n")"
worker_word "$LP_USER" "$n"
