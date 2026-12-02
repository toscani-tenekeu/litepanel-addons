#!/bin/bash
# The account's websites, the PHP version each one runs and the settings changed for it.
. "$LP_ADDON_DIR/lib.sh"
sys=$(system_version)
out="["; first=1
for d in ${LP_DOMAINS:-}; do
  [ -f "/var/lib/litepanel-addons/data/nginx/sites/$d" ] || continue
  v=$(domain_version "$d"); label="PHP ${v:-$sys}"; [ -z "$v" ] && label="$label (server default)"
  s=""; custom="Default"
  if [ -s "$SITEINI/$d" ]; then
    s=$(sed -e 's/_mb=/=/' -e 's/^memory_limit=/memory /;s/^upload_max_filesize=/upload /;s/^post_max_size=/post /;s/^max_execution_time=/time /' "$SITEINI/$d" | tr '\n' ',' | sed 's/,$//;s/,/, /g')
    custom="Custom"
  fi
  [ $first = 1 ] || out="$out,"; first=0
  out="$out{\"id\":\"$d\",\"domain\":\"$d\",\"version\":\"$label\",\"state\":\"$custom\",\"settings\":\"${s:--}\"}"
done
echo "$out]"
