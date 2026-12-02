#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
write_shells
if use_jail; then write_jail; fi
apply_conf
# A changed jail setting moves every member to the other shell.
sync_all
fail2ban_jail
echo "Saved."
