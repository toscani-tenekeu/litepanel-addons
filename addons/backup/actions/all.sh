#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
write_conf
background lp-backup-all "$LP_ADDON_DIR/run.sh" --all
echo "Backing up every account in the background. Use \"List backups\" in a few minutes."
