#!/bin/bash
. "$LP_ADDON_DIR/pages/_common.sh"
rows=()
while IFS='|' read -r id u d path login; do
  rows+=("{\"id\":\"$id\",\"domain\":\"$d\",\"path\":\"$path\",\"login\":\"$login\"}")
done < <(rows_of "$PR")
(IFS=,; echo "[${rows[*]}]")
