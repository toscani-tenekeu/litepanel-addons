#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
f=$(reg_file "$LP_USER" "$LP_ROW_ID"); [ -f "$f" ] || { echo "Not found." >&2; exit 1; }
# auto-on / auto-off say what to do; an older panel only knows the toggle.
want=1; case "${LP_ACTION:-}" in auto-off) want=0 ;; auto-on) want=1 ;; *) [ "$(get "$f" auto)" = 1 ] && want=0 ;; esac
if [ "$want" = 0 ]; then sed -i 's/^auto=.*/auto=0/' "$f"; echo "$LP_ROW_ID now updates only when you press Pull now."
else sed -i 's/^auto=.*/auto=1/' "$f"; echo "$LP_ROW_ID now updates itself every 10 minutes."; fi
