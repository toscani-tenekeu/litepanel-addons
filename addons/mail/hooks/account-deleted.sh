#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ensure_files
U="$LP_EVENT_USERNAME" awk -F'|' '$2!=ENVIRON["U"]' "$MB" > "$MB.new" && mv -f "$MB.new" "$MB"
U="$LP_EVENT_USERNAME" awk -F'|' '$2!=ENVIRON["U"]' "$FW" > "$FW.new" && mv -f "$FW.new" "$FW"
chmod 600 "$MB" "$FW"
regen
