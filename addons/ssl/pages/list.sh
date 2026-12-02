#!/bin/bash
# The account's websites and their certificates.
. "$LP_ADDON_DIR/lib.sh"
rows=()
for d in ${LP_DOMAINS:-}; do
  [ -f "$NGX/sites/$d" ] || continue
  cert_facts "$d"
  names="" exp="" left="" issuer="" auto="" red="" st="$C_STATUS"
  if [ "$C_STATE" != none ]; then
    names=$C_SANS exp=$C_END left=$C_LEFT issuer=$C_ISSUER
    if [ "$C_STATE" = custom ]; then auto="No (uploaded)"; else auto="Yes"; fi
    if redirect_on "$d"; then red="On"; else red="Off"; fi
  elif ! resolves "$d"; then names="Not pointing here yet"
  fi
  rows+=("$(python3 -c '
import json,sys
k=["id","domain","status","names","expires","days","issuer","auto","redirect","state","has"]
print(json.dumps(dict(zip(k, sys.argv[1:]))))' "$d" "$d" "$st" "$names" "$exp" "$left" "$issuer" "$auto" "$red" "$C_STATE" "$([ "$C_STATE" = none ] && echo no || echo yes)")")
done
(IFS=,; echo "[${rows[*]}]")
