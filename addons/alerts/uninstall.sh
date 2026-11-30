#!/bin/bash
set -euo pipefail
systemctl disable --now litepanel-alerts.timer 2>/dev/null || true
rm -f -- /etc/systemd/system/litepanel-alerts.timer /etc/systemd/system/litepanel-alerts.service /etc/litepanel/alerts.conf
systemctl daemon-reload
echo "Alerts stopped."
