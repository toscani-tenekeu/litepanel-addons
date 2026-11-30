#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
f=$(reg_file "$LP_USER" "$LP_ROW_ID"); [ -f "$f" ] || { echo "Not found." >&2; exit 1; }
echo "Sign in at $(get "$f" url)wp-admin/"
echo "Forgot the password? Use \"Lost your password?\" on that page."
