#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
systemctl disable --now litepanel-backup.timer 2>/dev/null || true
rm -f -- /etc/systemd/system/litepanel-backup.timer /etc/systemd/system/litepanel-backup.service /etc/litepanel/backup.conf
systemctl daemon-reload
echo "Backups stopped. Existing backups in $STORE were kept."
