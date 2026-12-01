#!/bin/bash
. "$LP_ADDON_DIR/pages/_common.sh"
rows=()
while IFS='|' read -r id u d code page; do
  rows+=("{\"id\":\"$id\",\"domain\":\"$d\",\"code\":\"$code\",\"page\":\"$page\"}")
done < <(rows_of "$EP")
(IFS=,; echo "[${rows[*]}]")
