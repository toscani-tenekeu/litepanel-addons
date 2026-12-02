#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for n in $(apps_of "$LP_EVENT_USERNAME"); do systemctl stop "$(unit "$LP_EVENT_USERNAME" "$n")" 2>/dev/null || true; done
