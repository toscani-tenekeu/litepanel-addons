#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
crontab -u "$LP_EVENT_USERNAME" -r 2>/dev/null || true
