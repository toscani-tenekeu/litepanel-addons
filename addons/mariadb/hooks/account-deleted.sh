#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for d in $(dbs_of "$LP_EVENT_USERNAME"); do sql "DROP DATABASE IF EXISTS \`$d\`;"; done
for u in $(users_of "$LP_EVENT_USERNAME"); do sql "DROP USER IF EXISTS '$u'@'localhost';"; done
