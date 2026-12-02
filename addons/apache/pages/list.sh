#!/bin/bash
# The account's websites and the engine each one uses.
. "$LP_ADDON_DIR/lib.sh"
out="["; first=1
for d in ${LP_DOMAINS:-}; do
  [ -f "$NGINX_DATA/sites/$d" ] || continue
  o=$(snippet_owner "$d")
  case "$o" in "") label="nginx"; e=nginx ;; apache) label="Apache"; e=apache ;; *) label="Another engine"; e=other ;; esac
  [ $first = 1 ] || out="$out,"; first=0
  out="$out{\"id\":\"$d\",\"domain\":\"$d\",\"engine\":\"$label\",\"engine_id\":\"$e\"}"
done
echo "$out]"
