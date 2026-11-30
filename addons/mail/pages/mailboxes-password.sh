#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
addr="$LP_ROW_ID"
[ "$(mb_user "$addr")" = "$LP_USER" ] || { echo "Not your email account." >&2; exit 1; }
pass="${LP_INPUT_PASSWORD:-}"; shown=0
if [ -z "$pass" ]; then pass=$(genpass 16); shown=1; fi
h=$(hash_pass "$pass")
A="$addr" H="$h" awk -F'|' -v OFS='|' '$1==ENVIRON["A"] {$4=ENVIRON["H"]} {print}' "$MB" > "$MB.new" && mv -f "$MB.new" "$MB"; chmod 600 "$MB"
regen
if [ "$shown" = 1 ]; then echo "New password for $addr: $pass   (shown only once)"; else echo "Password changed for $addr."; fi
