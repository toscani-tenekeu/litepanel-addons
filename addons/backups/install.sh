#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
command -v python3 >/dev/null || { if [ "$LP_FAMILY" = rhel ]; then dnf install -y -q python3 >/dev/null; else apt-get install -y -qq python3 >/dev/null; fi; }
install -d -m 700 "$STORE" "$LP_DATA_DIR" "$LP_DATA_DIR/schedules"
# The first Backups addon's timer: this addon takes over (its backups stay readable).
if systemctl is-enabled --quiet litepanel-backup.timer 2>/dev/null; then
  systemctl disable --now litepanel-backup.timer >/dev/null 2>&1 || true
  echo "The old Backups addon's daily timer is off: remove that addon when you like. Its backups can still be restored here."
fi
cat > /etc/systemd/system/litepanel-backups.service <<UNIT
[Unit]
Description=litePanel scheduled backups
[Service]
Type=oneshot
Nice=10
IOSchedulingClass=idle
Environment=LP_ADDON_DIR=$LP_ADDON_DIR
Environment=LP_DATA_DIR=$LP_DATA_DIR
EnvironmentFile=-$LP_DATA_DIR/settings.env
ExecStart=/bin/bash $LP_ADDON_DIR/schedule.sh
UNIT
cat > /etc/systemd/system/litepanel-backups.timer <<UNIT
[Unit]
Description=litePanel scheduled backups (hourly check)
[Timer]
OnCalendar=hourly
Persistent=true
[Install]
WantedBy=timers.target
UNIT
bash "$LP_ADDON_DIR/configure.sh" >/dev/null
systemctl daemon-reload
systemctl enable --now litepanel-backups.timer >/dev/null 2>&1
echo "Backups are ready. Parts available here: $(available). Add the backup part addons (files, databases, mail, DNS) for more."
