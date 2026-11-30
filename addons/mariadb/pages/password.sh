#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
name="$LP_ROW_ID"
if ! own "$name"; then echo "This database is not yours." >&2; exit 1; fi
pass=$(genpass)
sql "ALTER USER '$name'@'localhost' IDENTIFIED BY '$pass';"
echo "New password for $name: $pass   (shown only once)"
