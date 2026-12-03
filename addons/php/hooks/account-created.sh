#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
write_pool "$LP_EVENT_USERNAME"
sync_user_versions "$LP_EVENT_USERNAME"
apply
echo "PHP pool ready for $LP_EVENT_USERNAME"
# Workers that were running start again (after a suspension).
for n in $(workers_of "$LP_EVENT_USERNAME"); do
  wu=$(wunit "$LP_EVENT_USERNAME" "$n")
  if systemctl is-enabled -q "$wu" 2>/dev/null; then systemctl start "$wu" 2>/dev/null || true; fi
done
