#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ensure_files
U="$LP_EVENT_USERNAME" awk -F'|' -v OFS='|' '$2==ENVIRON["U"] {$5=1} {print}' "$MB" > "$MB.new" && mv -f "$MB.new" "$MB"; chmod 600 "$MB"
regen
