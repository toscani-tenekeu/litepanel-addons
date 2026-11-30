#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
write_conf
reload_sshd
echo "Saved."
