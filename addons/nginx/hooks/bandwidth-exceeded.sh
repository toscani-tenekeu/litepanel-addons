#!/bin/bash
# The core says an account used up its package's bandwidth this month: block its websites now
# (the 10-minute timer stays as a fallback and lifts the block when the month or the package changes).
. "$LP_ADDON_DIR/lib.sh"
# An event about a past month (a late hook) blocks nothing.
if [ -n "${LP_EVENT_MONTH:-}" ] && [ "$LP_EVENT_MONTH" != "$(date -u +%Y-%m)" ]; then echo "Event for $LP_EVENT_MONTH: nothing to do."; exit 0; fi
exec bash "$LP_ADDON_DIR/bandwidth.sh" block "${LP_EVENT_USERNAME:-}"
