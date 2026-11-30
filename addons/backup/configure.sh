#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
write_conf
h=$(num "${LP_SETTING_HOUR:-}" 2)
cat > /etc/systemd/system/litepanel-backup.timer <<UNIT
[Unit]
Description=litePanel daily backups

[Timer]
OnCalendar=*-*-* $(printf '%02d' "$h"):00:00
RandomizedDelaySec=20m
Persistent=true

[Install]
WantedBy=timers.target
UNIT
systemctl daemon-reload
systemctl enable litepanel-backup.timer >/dev/null 2>&1
systemctl restart litepanel-backup.timer
echo "Backups run daily around $(printf '%02d' "$h"):00 into $STORE."
