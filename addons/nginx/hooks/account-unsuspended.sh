#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
rm -f "$SUSP/$LP_EVENT_USERNAME"
for d in $(sites_of "$LP_EVENT_USERNAME"); do render "$d"; done
apply
