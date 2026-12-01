#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
name="$LP_ROW_ID"
own "$name" && dbs_of "$LP_USER" | grep -qx "$name" || { echo "This database is not yours." >&2; exit 1; }
pass=$(genpass)
LP_DBPASS="$pass" mjs "db0.getSiblingDB('$name').updateUser('$name', { pwd: process.env.LP_DBPASS })" >/dev/null
echo "New password for $name: $pass   (shown only once)"
