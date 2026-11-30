#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; d="$LP_ROW_ID"; f=$(reg_file "$u" "$d")
[ -f "$f" ] || { echo "Not found." >&2; exit 1; }
db=$(get "$f" db)
root="/home/$u/sites/$d/public"
# Files go as the account's own user.
if [ -d "$root" ]; then runuser -u "$u" -- find "$root" -mindepth 1 -delete; fi
if [[ "$db" =~ ^${u}_wp[0-9a-f]+$ ]]; then mariadb -e "DROP DATABASE IF EXISTS \`$db\`; DROP USER IF EXISTS '$db'@'localhost';"; fi
rm -f -- "$f"
echo "Removed the app from $d. The folder is empty now."
