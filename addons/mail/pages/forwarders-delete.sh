#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
addr="$LP_ROW_ID"
awk -F'|' -v u="$LP_USER" -v a="$addr" '$1==a && $2==u' "$FW" | grep -q . || { echo "Not your forwarder." >&2; exit 1; }
A="$addr" awk -F'|' '$1!=ENVIRON["A"]' "$FW" > "$FW.new" && mv -f "$FW.new" "$FW"; chmod 600 "$FW"
regen
echo "Deleted."
