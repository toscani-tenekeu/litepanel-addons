#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
install -d -m 700 "$CERTS"
install -d -m 755 "$SNIP" "$ACME"
# Settings for the timer, which runs outside the panel.
env | grep '^LP_SETTING_' | sed 's/=\(.*\)/="\1"/' > "$LP_DATA_DIR/settings.env"; chmod 600 "$LP_DATA_DIR/settings.env"
cat > /etc/systemd/system/litepanel-ssl-renew.service <<UNIT
[Unit]
Description=Renew litePanel site certificates and get missing ones

[Service]
Type=oneshot
EnvironmentFile=-$LP_DATA_DIR/settings.env
Environment=LP_ADDON_DIR=$LP_ADDON_DIR LP_DATA_DIR=$LP_DATA_DIR LP_FAMILY=$LP_FAMILY
ExecStart=-/usr/local/bin/litepanel cert renew --webroot $ACME --dir $CERTS
ExecStart=-/bin/bash $LP_ADDON_DIR/actions/issue-missing.sh
ExecStartPost=/bin/sh -c 'nginx -t && systemctl reload nginx'
UNIT
cat > /etc/systemd/system/litepanel-ssl-renew.timer <<UNIT
[Unit]
Description=Renew litePanel site certificates and get missing ones, every hour

[Timer]
OnCalendar=hourly
RandomizedDelaySec=10m
Persistent=true

[Install]
WantedBy=timers.target
UNIT
systemctl daemon-reload
systemctl enable --now litepanel-ssl-renew.timer >/dev/null 2>&1
for d in $(sites); do write_snippet "$d"; done
reload_nginx
echo "Ready. New domains get a certificate automatically, and any still missing is retried every hour."
