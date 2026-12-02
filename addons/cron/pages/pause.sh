#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
line=$(unb64 "$LP_ROW_ID") || { echo "Invalid job" >&2; exit 1; }
cur=$(crontab -u "$LP_USER" -l 2>/dev/null || true)
printf '%s\n' "$cur" | grep -qxF -- "$line" || { echo "This job no longer exists." >&2; exit 1; }
printf '%s\n' "$cur" | swap_line "$line" "$PAUSED$line" | crontab -u "$LP_USER" -
echo "Job paused. It will not run until you resume it."
