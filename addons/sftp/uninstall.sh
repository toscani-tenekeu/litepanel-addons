#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
rm -f "$CONF"
reload_sshd || true
# Accounts keep nologin shells and locked passwords, so they can't sign in any more.
for u in $(getent group litepanel-users | cut -d: -f4 | tr ',' ' '); do passwd -l "$u" >/dev/null 2>&1 || true; done
echo "SFTP turned off for hosting accounts."
