#!/bin/bash
# Redraws the OpenLiteSpeed configuration (the panel runs it when settings change;
# the PHP addon runs it after a version change).
. "$LP_ADDON_DIR/lib.sh"
[ -d "$LS/conf" ] || exit 0
[ -n "$(domains)" ] || exit 0
rebuild
# A new port: the sites' nginx snippets follow.
for d in $(domains); do
  if ours "$d" && ! grep -q "127.0.0.1:$(port);" "$SNIPAPP/$d.conf"; then write_proxy "$d"; nginx_render "$d" || true; fi
done
exit 0
