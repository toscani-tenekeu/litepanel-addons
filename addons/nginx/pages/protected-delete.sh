#!/bin/bash
. "$LP_ADDON_DIR/pages/_common.sh"
del_row "$PR" "$LP_ROW_ID"
rm -f "$HTP/$LP_ROW_ID"
echo "The folder is open again."
