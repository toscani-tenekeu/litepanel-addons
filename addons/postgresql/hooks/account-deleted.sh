#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
LP_USER="$LP_EVENT_USERNAME"
for d in $(dbs_of "$LP_USER"); do
  own "$d" || continue
  sql "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname='$d'" >/dev/null
  sql "DROP DATABASE IF EXISTS \"$d\"" >/dev/null
done
for r in $(roles_of "$LP_USER"); do own "$r" && sql "DROP ROLE IF EXISTS \"$r\"" >/dev/null; done
exit 0
