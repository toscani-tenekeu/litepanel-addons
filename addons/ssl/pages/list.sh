#!/bin/bash
# The account's websites and their certificates.
. "$LP_ADDON_DIR/lib.sh"
rows=()
for d in ${LP_DOMAINS:-}; do
  [ -f "$NGX/sites/$d" ] || continue
  f="$CERTS/$d/fullchain.pem"
  if [ -s "$f" ]; then
    end=$(openssl x509 -in "$f" -noout -enddate 2>/dev/null | cut -d= -f2)
    endt=$(date -d "$end" +%s 2>/dev/null || echo 0)
    left=$(( (endt - $(date +%s)) / 86400 ))
    names=$(cat "$CERTS/$d/names" 2>/dev/null || echo "$d")
    if [ "$left" -lt 0 ]; then st="Expired"; else st="Active"; fi
    exp=$(date -d "@$endt" '+%Y-%m-%d')
  elif resolves "$d"; then st="Missing"; names=""; exp=""
  else st="Not pointing here yet"; names=""; exp=""; fi
  rows+=("$(python3 -c 'import json,sys; print(json.dumps(dict(zip(["id","domain","status","names","expires"], sys.argv[1:]))))' "$d" "$d" "$st" "$names" "$exp")")
done
(IFS=,; echo "[${rows[*]}]")
