#!/bin/bash
set -euo pipefail
if [ "$LP_FAMILY" = rhel ]; then command -v nft >/dev/null || dnf install -y -q nftables >/dev/null
else command -v nft >/dev/null || DEBIAN_FRONTEND=noninteractive apt-get install -y -qq nftables >/dev/null; fi
cat > /etc/systemd/system/litepanel-firewall.service <<'UNIT'
[Unit]
Description=litePanel firewall rules
Before=network-pre.target
Wants=network-pre.target
ConditionPathExists=/etc/litepanel/firewall.nft

[Service]
Type=oneshot
ExecStart=/usr/sbin/nft -f /etc/litepanel/firewall.nft
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
# Rules saved before (litePanel without this addon) keep working at boot.
[ -f /etc/litepanel/firewall.nft ] && systemctl enable litepanel-firewall.service >/dev/null 2>&1 || true
echo "The firewall page is ready. Nothing changes until you turn the firewall on there."
