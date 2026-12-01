#!/bin/bash
# A deleted account's backups are kept: they are how it can be restored. Only its schedule goes.
. "$LP_ADDON_DIR/lib.sh"
u="${LP_EVENT_USERNAME:-}"
valid_user "$u" && rm -f -- "$LP_DATA_DIR/schedules/$u"
exit 0
