#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
failed=0; n=0
for d in $(sites); do
  if [ ! -s "$CERTS/$d/fullchain.pem" ] && [ ! -e "$NOAUTO/$d" ]; then
    n=$((n+1))
    issue "$d" || { failed=$((failed+1)); echo "Could not get a certificate for $d"; }
  fi
done
[ "$n" -gt 0 ] || echo "Every site already has a certificate."
[ "$failed" -eq 0 ]
