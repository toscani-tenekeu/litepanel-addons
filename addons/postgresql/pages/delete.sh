#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
name="$LP_ROW_ID"
own "$name" || { echo "This database is not yours." >&2; exit 1; }
sql "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname='$name'" >/dev/null
sql "DROP DATABASE IF EXISTS \"$name\"" >/dev/null
sql "DROP ROLE IF EXISTS \"$name\"" >/dev/null
echo "Deleted $name."
