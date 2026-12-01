#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
rows=()
for d in ${LP_DOMAINS:-}; do
  [ -f "$SITES_REG/$d" ] || continue
  [[ "$d" =~ ^[a-z0-9.-]+$ ]] || continue
  rows+=("$(timeout 60 python3 -I "$LP_ADDON_DIR/summary.py" "$LOGS" "$d" "$CACHE/$d.json" 2>/dev/null || echo "{\"id\":\"$d\",\"domain\":\"$d\",\"today\":\"-\",\"week\":\"-\",\"month\":\"-\",\"views\":\"-\",\"data\":\"-\",\"top\":\"-\"}")")
done
(IFS=,; echo "[${rows[*]}]")
