#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
write_pool "$LP_EVENT_USERNAME"
sync_user_versions "$LP_EVENT_USERNAME"
apply
echo "PHP pool ready for $LP_EVENT_USERNAME"
