#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
write_logrotate
write_global
apply
echo "Saved."
