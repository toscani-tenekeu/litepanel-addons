#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
name="$LP_ROW_ID"
own "$name" || { echo "This database is not yours." >&2; exit 1; }
pass=$(genpass)
sql "ALTER ROLE \"$name\" PASSWORD '$pass'" >/dev/null
echo "New password for $name: $pass   (shown only once)"
