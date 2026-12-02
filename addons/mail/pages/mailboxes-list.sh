#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ensure_files
host=$(mailhost); rows=()
while IFS='|' read -r addr user quota hash susp; do
  [ "$user" = "$LP_USER" ] || continue
  d=${addr#*@}; l=${addr%@*}
  used=$(du -sm "/home/$user/mail/$d/$l" 2>/dev/null | cut -f1 || true)
  st=Active; [ "$susp" = 1 ] && st=Suspended
  rows+=("{\"id\":\"$addr\",\"address\":\"$addr\",\"status\":\"$st\",\"quota\":\"$quota MB\",\"used\":\"${used:-0} MB\",\"server\":\"$host\"}")
done < "$MB"
(IFS=,; echo "[${rows[*]}]")
