#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for n in $(apps_of "$LP_EVENT_USERNAME"); do
  u=$(unit "$LP_EVENT_USERNAME" "$n")
  systemctl is-enabled -q "$u" 2>/dev/null && systemctl start "$u" 2>/dev/null || true
done
