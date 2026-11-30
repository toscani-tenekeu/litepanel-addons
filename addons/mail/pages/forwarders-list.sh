#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ensure_files; rows=()
while IFS='|' read -r addr user dest; do
  [ "$user" = "$LP_USER" ] || continue
  rows+=("{\"id\":\"$addr\",\"from\":\"$addr\",\"to\":\"$(json "${dest//,/, }")\"}")
done < "$FW"
(IFS=,; echo "[${rows[*]}]")
