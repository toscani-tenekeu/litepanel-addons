#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
name="$LP_ROW_ID"
own "$name" && dbs_of "$LP_USER" | grep -qx "$name" || { echo "This database is not yours." >&2; exit 1; }
mjs "const d = db0.getSiblingDB('$name'); try { d.dropUser('$name') } catch (e) {}; d.dropDatabase()" >/dev/null
sed -i "/^$name\$/d" "$REGD/$LP_USER"
echo "Deleted $name."
