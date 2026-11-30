#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for d in ${LP_EVENT_DOMAINS:-}; do if zone_exists "$d"; then pu delete-zone "$d" >/dev/null; flush "$d"; fi; done
