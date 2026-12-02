#!/bin/bash
# A new domain stays on nginx. A new alias of a LiteSpeed site must be known to OpenLiteSpeed too.
. "$LP_ADDON_DIR/lib.sh"
if [ "${LP_EVENT_KIND:-}" = alias ] && [ -f "$REG/${LP_EVENT_PARENT:-none}" ]; then rebuild; fi
exit 0
