#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
write_conf
background "lp-backup-$LP_USER" "$LP_ADDON_DIR/run.sh" "$LP_USER"
echo "Backup started. Refresh this page in a minute."
