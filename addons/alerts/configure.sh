#!/bin/bash
# Saves the settings for the timer and (re)creates it.
set -euo pipefail
cd /
num() { case "${1:-}" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }
install -d -m 700 /etc/litepanel "$LP_DATA_DIR" "$LP_DATA_DIR/state"
{
  echo "# Managed by litePanel (alerts addon)."
  printf 'EMAIL=%q\n' "${LP_SETTING_EMAIL:-}"
  printf 'TG_TOKEN=%q\n' "${LP_SETTING_TELEGRAM_TOKEN:-}"
  printf 'TG_CHAT=%q\n' "${LP_SETTING_TELEGRAM_CHAT:-}"
  printf 'WEBHOOK=%q\n' "${LP_SETTING_WEBHOOK:-}"
  echo "DISK_PCT=$(num "${LP_SETTING_DISK_PCT:-}" 90)"
  echo "RAM_PCT=$(num "${LP_SETTING_RAM_PCT:-}" 92)"
  echo "LOAD_PER_CPU=$(num "${LP_SETTING_LOAD_PER_CPU:-}" 3)"
  echo "CERT_DAYS=$(num "${LP_SETTING_CERT_DAYS:-}" 14)"
  printf 'DATA=%q\n' "$LP_DATA_DIR"
} > /etc/litepanel/alerts.conf
chmod 600 /etc/litepanel/alerts.conf
cat > /etc/systemd/system/litepanel-alerts.service <<UNIT
[Unit]
Description=litePanel alerts check

[Service]
Type=oneshot
Nice=10
ExecStart=/bin/bash $LP_ADDON_DIR/run.sh
UNIT
cat > /etc/systemd/system/litepanel-alerts.timer <<UNIT
[Unit]
Description=litePanel alerts every 5 minutes

[Timer]
OnBootSec=2min
OnUnitActiveSec=5min

[Install]
WantedBy=timers.target
UNIT
systemctl daemon-reload
systemctl enable --now litepanel-alerts.timer >/dev/null 2>&1
ways=""
[ -n "${LP_SETTING_EMAIL:-}" ] && ways="$ways email"
[ -n "${LP_SETTING_TELEGRAM_TOKEN:-}" ] && [ -n "${LP_SETTING_TELEGRAM_CHAT:-}" ] && ways="$ways Telegram"
[ -n "${LP_SETTING_WEBHOOK:-}" ] && ways="$ways webhook"
echo "Alerts check every 5 minutes. Sending by:${ways:- nothing yet (set an email, Telegram or webhook)}."
