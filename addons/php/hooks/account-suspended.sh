#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
for n in $(workers_of "$LP_EVENT_USERNAME"); do systemctl stop "$(wunit "$LP_EVENT_USERNAME" "$n")" 2>/dev/null || true; done
remove_pool "$LP_EVENT_USERNAME"
apply
