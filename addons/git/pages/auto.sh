#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
f=$(reg_file "$LP_USER" "$LP_ROW_ID"); [ -f "$f" ] || { echo "Not found." >&2; exit 1; }
if [ "$(get "$f" auto)" = 1 ]; then sed -i 's/^auto=.*/auto=0/' "$f"; echo "$LP_ROW_ID now updates only when you press Pull now."
else sed -i 's/^auto=.*/auto=1/' "$f"; echo "$LP_ROW_ID now updates itself every 10 minutes."; fi
