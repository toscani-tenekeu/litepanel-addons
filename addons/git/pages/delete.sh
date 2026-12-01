#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
f=$(reg_file "$LP_USER" "$LP_ROW_ID"); [ -f "$f" ] || { echo "Not found." >&2; exit 1; }
rm -f -- "$f"
echo "$LP_ROW_ID no longer deploys from Git. Its files stay in place."
