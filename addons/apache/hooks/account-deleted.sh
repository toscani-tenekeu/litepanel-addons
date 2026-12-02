#!/bin/bash
# The account's domains leave Apache.
. "$LP_ADDON_DIR/lib.sh"
u="${LP_EVENT_USERNAME:?}"
[ -f "$DOMAINS" ] || exit 0
for d in $(awk -v u="$u" '$2 == u {print $1}' "$DOMAINS"); do drop_files "$d"; forget "$d"; done
apache_reload || true
nginx -t >/dev/null 2>&1 && systemctl reload nginx || true
exit 0
