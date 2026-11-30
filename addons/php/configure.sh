#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
for u in $(members); do write_pool "$u"; done
apply
echo "Applied to $(members | wc -l) account(s)."
