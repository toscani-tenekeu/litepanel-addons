#!/bin/bash
set -uo pipefail
nft list table inet litepanel >/dev/null 2>&1 && nft delete table inet litepanel
systemctl disable litepanel-firewall.service >/dev/null 2>&1 || true
rm -f /etc/systemd/system/litepanel-firewall.service /etc/litepanel/firewall.nft
systemctl daemon-reload
echo "litePanel's firewall rules are gone: every port is open again. Your provider's firewall, if any, is unchanged."
