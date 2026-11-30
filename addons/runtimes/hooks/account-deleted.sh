#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for n in $(apps_of "$LP_EVENT_USERNAME"); do remove_app "$LP_EVENT_USERNAME" "$n"; done
rmdir "$APPS/$LP_EVENT_USERNAME" 2>/dev/null || true
