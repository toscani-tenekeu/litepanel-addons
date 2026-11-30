#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
LP_USER="$LP_EVENT_USERNAME"
for r in $(roles_of "$LP_USER"); do
  own "$r" || continue
  sql "ALTER ROLE \"$r\" NOLOGIN" >/dev/null
  sql "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE usename='$r'" >/dev/null
done
