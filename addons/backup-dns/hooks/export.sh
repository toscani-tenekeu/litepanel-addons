#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
wanted dns || exit 0
di=/var/lib/litepanel-addons/installed/dns
[ -f "$di/lib.sh" ] || exit 0
mkdir -p "$dir/dns"
n=0
for z in $(litepanel domains 2>/dev/null | awk -v u="$u" '$4 == u && ($2 == "domain" || $2 == "alias") {print $1}'); do
  ( export LP_ADDON_DIR="$di" LP_DATA_DIR=/var/lib/litepanel-addons/data/dns; . "$di/lib.sh"; pu list-zone "$z" ) > "$dir/dns/$z.zone" 2>/dev/null && n=$((n + 1)) || rm -f "$dir/dns/$z.zone"
done
echo "dns: $n zone(s)"
