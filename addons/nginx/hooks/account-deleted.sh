#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for d in $(sites_of "$LP_EVENT_USERNAME"); do rm -f "$REG/$d" "$SITES/$d.conf"; rm -rf "$ALIASES/$d"; done
rm -f "$SUSP/$LP_EVENT_USERNAME"
apply
