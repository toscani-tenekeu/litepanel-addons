#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
install -d -m 700 "$CERTS"
install -d -m 755 "$SNIP" "$ACME"
cat > /etc/systemd/system/litepanel-ssl-renew.service <<UNIT
[Unit]
Description=Renew litePanel site certificates

[Service]
Type=oneshot
ExecStart=/usr/local/bin/litepanel cert renew --webroot $ACME --dir $CERTS
ExecStartPost=/bin/sh -c 'nginx -t && systemctl reload nginx'
UNIT
cat > /etc/systemd/system/litepanel-ssl-renew.timer <<UNIT
[Unit]
Description=Renew litePanel site certificates daily

[Timer]
OnCalendar=daily
RandomizedDelaySec=3h
Persistent=true

[Install]
WantedBy=timers.target
UNIT
systemctl daemon-reload
systemctl enable --now litepanel-ssl-renew.timer >/dev/null 2>&1
for d in $(sites); do write_snippet "$d"; done
reload_nginx
echo "Ready. New domains get a certificate automatically. Use \"Get missing certificates\" for existing ones."
