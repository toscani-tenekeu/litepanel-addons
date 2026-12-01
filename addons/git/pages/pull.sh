#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
f=$(reg_file "$LP_USER" "$LP_ROW_ID"); [ -f "$f" ] || { echo "Not found." >&2; exit 1; }
echo "Updated $LP_ROW_ID to: $(pull "$LP_USER" "$LP_ROW_ID")"
