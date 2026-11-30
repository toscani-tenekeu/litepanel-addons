#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="${LP_EVENT_USERNAME:-}"
if [ "${LP_SETTING_KEEP_DELETED:-1}" != "1" ] && [[ "$u" =~ ^[a-z][a-z0-9]{2,15}$ ]] && [ -d "$STORE/$u" ]; then
  find "$STORE/$u" -maxdepth 1 -type f -delete
  rmdir "$STORE/$u" 2>/dev/null || true
fi
