#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
U="$LP_USER"; d="$LP_ROW_ID"; f=$(reg_file "$U" "$d")
[ -f "$f" ] || { echo "Not found." >&2; exit 1; }
root="/home/$U/sites/$d/public"
# Files go as the account's own user (and any data folder an app keeps next to the site).
if [ -d "$root" ]; then runuser -u "$U" -- find "$root" -mindepth 1 -delete; fi
extra=$(get "$f" extra)
if [ -n "$extra" ] && [[ "$extra" == "/home/$U/sites/$d/"* ]] && [ -d "$extra" ]; then runuser -u "$U" -- rm -rf -- "$extra"; fi
db=$(get "$f" db); [ -n "$db" ] && drop_db "$db"
rm -f -- "$f"
echo "Removed the app from $d. The folder is empty now."
