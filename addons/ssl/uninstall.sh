#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
systemctl disable --now litepanel-ssl-renew.timer 2>/dev/null || true
rm -f /etc/systemd/system/litepanel-ssl-renew.service /etc/systemd/system/litepanel-ssl-renew.timer
systemctl daemon-reload
rm -rf "$SNIP"
nginx -t 2>/dev/null && systemctl reload nginx || true
echo "HTTPS turned off for all sites. Certificates were deleted."
