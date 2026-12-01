#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ensure_files
d="$LP_EVENT_DOMAIN"
D="$d" awk -F'|' '{split($1,a,"@")} a[2]!=ENVIRON["D"]' "$MB" > "$MB.new" && mv -f "$MB.new" "$MB"
D="$d" awk -F'|' '{split($1,a,"@")} a[2]!=ENVIRON["D"]' "$FW" > "$FW.new" && mv -f "$FW.new" "$FW"
chmod 600 "$MB" "$FW"
if [ -d "$DKIM/keys/$d" ]; then find "$DKIM/keys/$d" -maxdepth 1 -type f -delete; rmdir "$DKIM/keys/$d" 2>/dev/null || true; fi
regen
# The messages go only when asked (the panel's "Also delete the email"); otherwise they stay in ~/mail.
if [ "${LP_EVENT_DELETE_MAIL:-0}" = 1 ] && id "$LP_EVENT_USERNAME" >/dev/null 2>&1; then runuser -u "$LP_EVENT_USERNAME" -- sh -c 'cd / && rm -rf -- "$1/mail/$2"' sh "/home/$LP_EVENT_USERNAME" "$d"; fi
