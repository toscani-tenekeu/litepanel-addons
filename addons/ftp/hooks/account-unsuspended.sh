#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for l in $(rows_of "${LP_EVENT_USERNAME:-}" | cut -d'|' -f1); do pp usermod "$l" -r "" >/dev/null 2>&1 || true; done
exit 0
