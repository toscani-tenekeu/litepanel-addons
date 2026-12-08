#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
[ "$LP_ROW_ID" = "$LP_USER" ] || { echo "Not your account." >&2; exit 1; }
passwd -d "$LP_USER" >/dev/null; passwd -l "$LP_USER" >/dev/null
runuser -u "$LP_USER" -- rm -f -- "/home/$LP_USER/.ssh/authorized_keys"
echo "SFTP access removed."
