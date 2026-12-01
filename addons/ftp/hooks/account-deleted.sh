#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for l in $(rows_of "${LP_EVENT_USERNAME:-}" | cut -d'|' -f1); do remove_login "$l"; done
exit 0
