#!/bin/bash
# A suspended account's FTP logins stop working until it is unsuspended.
. "$LP_ADDON_DIR/lib.sh"
for l in $(rows_of "${LP_EVENT_USERNAME:-}" | cut -d'|' -f1); do pp usermod "$l" -r 127.0.0.255/32 >/dev/null 2>&1 || true; done
exit 0
