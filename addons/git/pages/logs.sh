#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
f=$(reg_file "$LP_USER" "$LP_ROW_ID"); [ -f "$f" ] || { echo "Not found." >&2; exit 1; }
echo "After each pull:"
if [ -s "$DEPLOY/${LP_USER}__$LP_ROW_ID" ]; then cat "$DEPLOY/${LP_USER}__$LP_ROW_ID"; else echo "(nothing)"; fi
echo
if [ -f "$LOGS/${LP_USER}__$LP_ROW_ID.log" ]; then echo "Last deploy:"; tail -60 "$LOGS/${LP_USER}__$LP_ROW_ID.log" | sed "s/\x1b\[[0-9;?]*[A-Za-z]//g"; else echo "No deploy yet."; fi
