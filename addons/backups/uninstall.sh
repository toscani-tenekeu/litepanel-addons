#!/bin/bash
systemctl disable --now litepanel-backups.timer >/dev/null 2>&1 || true
rm -f /etc/systemd/system/litepanel-backups.timer /etc/systemd/system/litepanel-backups.service
systemctl daemon-reload
echo "Scheduled backups are off. The backups in /var/backups/litepanel are kept."
