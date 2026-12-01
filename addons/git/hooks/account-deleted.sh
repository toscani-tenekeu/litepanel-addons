#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="${LP_EVENT_USERNAME:-}"; [[ "$u" =~ ^[a-z][a-z0-9]{2,15}$ ]] || exit 0
find "$REG" -maxdepth 1 -type f -name "${u}__*" -delete 2>/dev/null || true
