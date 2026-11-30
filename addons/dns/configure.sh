#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
write_conf
systemctl restart pdns
echo "Saved. New zones use these values; existing records were not changed."
