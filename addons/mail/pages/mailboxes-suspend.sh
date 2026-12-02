#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
addr="$LP_ROW_ID"
[ "$(mb_user "$addr")" = "$LP_USER" ] || { echo "Not your email account." >&2; exit 1; }
A="$addr" awk -F'|' -v OFS='|' '$1==ENVIRON["A"] {$5=1} {print}' "$MB" > "$MB.new" && mv -f "$MB.new" "$MB"; chmod 600 "$MB"
regen
echo "$addr is suspended: it can no longer sign in."
