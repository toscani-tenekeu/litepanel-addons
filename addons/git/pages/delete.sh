#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
f=$(reg_file "$LP_USER" "$LP_ROW_ID"); [ -f "$f" ] || { echo "Not found." >&2; exit 1; }
systemctl stop "$(deploy_unit "$LP_USER" "$LP_ROW_ID")" >/dev/null 2>&1 || true
rm -f -- "$f" "$DEPLOY/${LP_USER}__$LP_ROW_ID" "$LOGS/${LP_USER}__$LP_ROW_ID.log" "$LOGS/${LP_USER}__$LP_ROW_ID.state" "$LOGS/${LP_USER}__$LP_ROW_ID.queued" "$STEPS/${LP_USER}__$LP_ROW_ID.sh"
echo "$LP_ROW_ID no longer deploys from Git. Its files stay in place."
