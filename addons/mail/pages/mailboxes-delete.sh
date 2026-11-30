#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
addr="$LP_ROW_ID"
[ "$(mb_user "$addr")" = "$LP_USER" ] || { echo "Not your email account." >&2; exit 1; }
A="$addr" awk -F'|' '$1!=ENVIRON["A"]' "$MB" > "$MB.new" && mv -f "$MB.new" "$MB"; chmod 600 "$MB"
regen
d=${addr#*@}; l=${addr%@*}
# The mail goes too, removed by the account's own user.
runuser -u "$LP_USER" -- sh -c 'cd / && rm -rf -- "$1/mail/$2/$3"' sh "/home/$LP_USER" "$d" "$l"
echo "Deleted $addr and its mail."
