#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
echo "PowerDNS: $(systemctl is-active pdns) on $(listen_addrs):53"
echo
pu list-all-zones 2>/dev/null || echo "No zones."
