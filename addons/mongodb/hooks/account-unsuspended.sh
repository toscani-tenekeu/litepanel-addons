#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
LP_USER="$LP_EVENT_USERNAME"
for d in $(dbs_of "$LP_USER"); do own "$d" && mjs "db0.getSiblingDB('$d').updateUser('$d', { roles: [{ role: 'readWrite', db: '$d' }, { role: 'dbAdmin', db: '$d' }] })" >/dev/null || true; done
exit 0
