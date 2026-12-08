#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
n="$LP_ROW_ID"
[[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] && [ -f "$APPS/$LP_USER/$n" ] || { echo "This app is not yours." >&2; exit 1; }
write_unit "$LP_USER" "$n"
systemctl enable "$(unit "$LP_USER" "$n")" >/dev/null 2>&1
systemctl restart "$(unit "$LP_USER" "$n")"
sleep 2
if systemctl is-active -q "$(unit "$LP_USER" "$n")"; then echo "$n is running."; else echo "$n did not start. Open Logs to see why."; fi
