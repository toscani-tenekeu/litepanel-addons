#!/bin/bash
# The domain's PHP version choice goes with it.
. "$LP_ADDON_DIR/lib.sh"
detect
d="$LP_EVENT_DOMAIN"
u=$(awk -v d="$d" '$1 == d {print $2; exit}' "$DOMV" 2>/dev/null || true)
[ -n "$u" ] || exit 0
awk -v d="$d" '$1 != d' "$DOMV" > "$DOMV.new" && mv -f "$DOMV.new" "$DOMV"
rm -f -- "$SNIP/by-domain/$d"
sync_user_versions "$u"
apply
sync_path "$u"
