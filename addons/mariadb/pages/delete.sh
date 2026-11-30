#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
name="$LP_ROW_ID"
if ! own "$name"; then echo "This database is not yours." >&2; exit 1; fi
sql "DROP DATABASE IF EXISTS \`$name\`; DROP USER IF EXISTS '$name'@'localhost';"
echo "Deleted $name."
