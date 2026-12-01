#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ensure_files
rows=()
while IFS='|' read -r d user dest; do
  [ "$user" = "$LP_USER" ] || continue
  rows+=("{\"id\":\"$d\",\"domain\":\"$d\",\"destination\":\"$dest\"}")
done < "$CA"
(IFS=,; echo "[${rows[*]}]")
