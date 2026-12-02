#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
write_logrotate
write_global
apply
setup_bandwidth
bash "$LP_ADDON_DIR/bandwidth.sh" check >/dev/null 2>&1 || true
echo "Saved."
