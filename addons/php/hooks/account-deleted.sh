#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
u="$LP_EVENT_USERNAME"
for n in $(workers_of "$u"); do remove_worker "$u" "$n"; done
rmdir "$WORKERS/$u" 2>/dev/null || true
remove_pool "$u"
if [ -f "$DOMV" ]; then
  for d in $(awk -v u="$u" '$2 == u {print $1}' "$DOMV"); do rm -f -- "$SNIP/by-domain/$d"; done
  awk -v u="$u" '$2 != u' "$DOMV" > "$DOMV.new" && mv -f "$DOMV.new" "$DOMV"
fi
apply
