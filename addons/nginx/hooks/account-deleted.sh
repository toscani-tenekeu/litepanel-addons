#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for d in $(sites_of "$LP_EVENT_USERNAME"); do rm -f "$REG/$d" "$SITES/$d.conf"; rm -rf "$ALIASES/$d"; forget_root "$d"; done
rm -f "$SUSP/$LP_EVENT_USERNAME"
rm -f -- "${BWBLOCK:?}/${LP_EVENT_USERNAME:?}" "${LP_DATA_DIR:?}/bandwidth/lifted/${LP_EVENT_USERNAME:?}"
apply
# Its redirects, protected folders and error pages.
extras_init
u="${LP_EVENT_USERNAME:-}"
for f in "$RD" "$PR" "$EP"; do
  for id in $(awk -F'|' -v u="$u" '$2 == u {print $1}' "$f"); do rm -f "$HTP/$id"; done
  awk -F'|' -v u="$u" '$2 != u' "$f" > "$f.new" && mv -f "$f.new" "$f"; chmod 600 "$f"
done
exit 0
