#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
l="$LP_ROW_ID"; pass="${LP_INPUT_PASSWORD:-}"
rows_of "$LP_USER" | grep -q "^$l|" || { echo "Not found." >&2; exit 1; }
[ ${#pass} -ge 10 ] && [ ${#pass} -le 100 ] || { echo "Use a password of 10 to 100 characters." >&2; exit 1; }
printf '%s\n%s\n' "$pass" "$pass" | pp passwd "$l" >/dev/null
echo "Password changed for $l."
