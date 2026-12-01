#!/bin/bash
# Suspended: the database users keep no rights until the account is back.
. "$LP_ADDON_DIR/lib.sh"
LP_USER="$LP_EVENT_USERNAME"
for d in $(dbs_of "$LP_USER"); do own "$d" && mjs "db0.getSiblingDB('$d').updateUser('$d', { roles: [] })" >/dev/null || true; done
exit 0
