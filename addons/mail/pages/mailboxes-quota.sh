#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
addr="$LP_ROW_ID"
[ "$(mb_user "$addr")" = "$LP_USER" ] || { echo "Not your email account." >&2; exit 1; }
q=$(num "${LP_INPUT_QUOTA%.*}" 0); [ "$q" -ge 10 ] || { echo "Use at least 10 MB." >&2; exit 1; }
A="$addr" Q="$q" awk -F'|' -v OFS='|' '$1==ENVIRON["A"] {$3=ENVIRON["Q"]} {print}' "$MB" > "$MB.new" && mv -f "$MB.new" "$MB"; chmod 600 "$MB"
regen
echo "$addr can now hold $q MB."
