#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
f=$(reg_file "$LP_USER" "$LP_ROW_ID"); [ -f "$f" ] || { echo "Not found." >&2; exit 1; }
start_deploy "$LP_USER" "$LP_ROW_ID"
deploy_word "$LP_USER" "$LP_ROW_ID" "$(wait_deploy "$LP_USER" "$LP_ROW_ID" 90)"
