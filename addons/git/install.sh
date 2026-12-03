#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
if [ "$LP_FAMILY" = rhel ]; then dnf install -y -q git-core openssh-clients; else apt-get install -y -qq git openssh-client >/dev/null; fi
install -d -m 700 "$REG" "$DEPLOY" "$LOGS"
install -d -m 711 /var/lib/litepanel-git "$STEPS"
cat > /etc/systemd/system/litepanel-git-pull.service <<UNIT
[Unit]
Description=litePanel: update the Git repositories set to update themselves

[Service]
Type=oneshot
Environment=LP_ADDON_DIR=$LP_ADDON_DIR LP_DATA_DIR=$LP_DATA_DIR LP_FAMILY=$LP_FAMILY
ExecStart=/bin/bash $LP_ADDON_DIR/auto-pull.sh
Nice=10
UNIT
cat > /etc/systemd/system/litepanel-git-pull.timer <<UNIT
[Unit]
Description=litePanel: update Git repositories every 10 minutes

[Timer]
OnCalendar=*:0/10
RandomizedDelaySec=60
Persistent=true

[Install]
WantedBy=timers.target
UNIT
systemctl daemon-reload
systemctl enable --now litepanel-git-pull.timer >/dev/null 2>&1
git --version
