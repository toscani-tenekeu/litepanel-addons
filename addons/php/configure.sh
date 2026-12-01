#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
system_version >/dev/null
for u in $(members); do write_pool "$u"; sync_user_versions "$u"; done
apply
echo "Applied to $(members | wc -l) account(s)."
