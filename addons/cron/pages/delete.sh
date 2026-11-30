#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
line=$(unb64 "$LP_ROW_ID") || { echo "Invalid job" >&2; exit 1; }
cur=$(crontab -u "$LP_USER" -l 2>/dev/null || true)
printf '%s\n' "$cur" | grep -qxF -- "$line" || { echo "This job no longer exists." >&2; exit 1; }
# Remove the first matching line only.
printf '%s\n' "$cur" | L="$line" awk 'BEGIN{l=ENVIRON["L"]; done=0} !done && $0==l {done=1; next} {print}' | crontab -u "$LP_USER" -
echo "Deleted."
