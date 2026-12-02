#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
echo "OpenLiteSpeed $(cat "$LS/VERSION" 2>/dev/null) is $(systemctl is-active lshttpd 2>/dev/null || true) on 127.0.0.1:$(port) (WebAdmin on 127.0.0.1:7080 only)."
n=0; for d in $(domains); do n=$((n+1)); echo "  $d ($(owner_of "$d"), PHP $(php_for "$d" "$(owner_of "$d")"))"; done
echo "$n site(s) on LiteSpeed; all others are served by nginx."
