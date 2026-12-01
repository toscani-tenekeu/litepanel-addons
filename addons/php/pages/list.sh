#!/bin/bash
# The account's websites and the PHP version each one runs.
. "$LP_ADDON_DIR/lib.sh"
sys=$(system_version)
out="["; first=1
for d in ${LP_DOMAINS:-}; do
  [ -f "/var/lib/litepanel-addons/data/nginx/sites/$d" ] || continue
  v=$(domain_version "$d"); label="PHP ${v:-$sys}"; [ -z "$v" ] && label="$label (server default)"
  [ $first = 1 ] || out="$out,"; first=0
  out="$out{\"id\":\"$d\",\"domain\":\"$d\",\"version\":\"$label\"}"
done
echo "$out]"
