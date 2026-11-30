#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
LP_USER="$LP_EVENT_USERNAME"
for r in $(roles_of "$LP_USER"); do own "$r" && sql "ALTER ROLE \"$r\" LOGIN" >/dev/null; done
exit 0
