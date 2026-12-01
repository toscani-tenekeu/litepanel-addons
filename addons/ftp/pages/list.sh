#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
host="${LP_SETTING_PUBLIC_HOST:-$(hostname -f 2>/dev/null || hostname)}"
rows=()
while IFS='|' read -r login u folder; do
  [ -n "$login" ] || continue
  rows+=("{\"id\":\"$login\",\"login\":\"$login\",\"folder\":\"~/${folder}\",\"server\":\"$host (port 21, TLS)\"}")
done < <(rows_of "$LP_USER")
(IFS=,; echo "[${rows[*]}]")
