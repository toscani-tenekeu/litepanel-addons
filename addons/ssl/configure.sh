#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for d in $(sites); do write_snippet "$d"; done
reload_nginx
echo "Saved."
