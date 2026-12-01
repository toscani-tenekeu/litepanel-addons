#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
wanted dns || exit 0
[ -d "$dir/dns" ] || { echo "dns: not in this backup"; exit 0; }
di=/var/lib/litepanel-addons/installed/dns
[ -f "$di/lib.sh" ] || { echo "The DNS addon is not installed here" >&2; exit 1; }
n=0
for f in "$dir"/dns/*.zone; do
  [ -e "$f" ] || continue
  z=$(basename "$f" .zone)
  [ -z "$sel" ] || [ "$z" = "$sel" ] || continue
  # Only zones of this account's domains here.
  litepanel domains 2>/dev/null | awk -v u="$u" -v z="$z" '$1 == z && $4 == u {f=1} END {exit !f}' || { echo "dns: $z is not a domain of $u here, skipped"; continue; }
  # The DNS server's tool runs as its own user: give it a copy it can read.
  tmpz=$(mktemp /tmp/lp-zone-XXXXXX); cp "$f" "$tmpz"; chmod 644 "$tmpz"
  if ( export LP_ADDON_DIR="$di" LP_DATA_DIR=/var/lib/litepanel-addons/data/dns; . "$di/lib.sh"
       zone_exists "$z" && pu delete-zone "$z" >/dev/null
       pu load-zone "$z" "$tmpz" >/dev/null || exit 1
       pu rectify-zone "$z" >/dev/null 2>&1 || true; flush "$z" ); then
    n=$((n + 1))
  else
    echo "dns: $z could not be restored" >&2
  fi
  rm -f -- "$tmpz"
done
echo "dns: $n zone(s) restored${sel:+ ($sel)}"
