#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for u in $(users_of "$LP_EVENT_USERNAME"); do sql "ALTER USER '$u'@'localhost' ACCOUNT UNLOCK;"; done
