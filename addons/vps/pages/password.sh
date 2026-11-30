#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ct="$LP_ROW_ID"; mine "$ct" || { echo "Not your VPS." >&2; exit 1; }
[ "$(incus list "$ct" --format csv -c s)" = RUNNING ] || { echo "Start the VPS first." >&2; exit 1; }
p=$(genpass)
printf 'root:%s\n' "$p" | incus exec "$ct" -- chpasswd
echo "New root password: $p   (shown only once)"
