#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
l="$LP_ROW_ID"
rows_of "$LP_USER" | grep -q "^$l|" || { echo "Not found." >&2; exit 1; }
remove_login "$l"
echo "FTP account $l removed. Its files stay."
