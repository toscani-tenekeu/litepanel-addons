#!/bin/bash
set -euo pipefail
systemctl disable --now fail2ban 2>/dev/null || true
rm -f /etc/fail2ban/jail.d/litepanel.local /etc/fail2ban/filter.d/litepanel.conf
if [ "$LP_FAMILY" = rhel ]; then
  dnf remove -y -q fail2ban-server fail2ban-systemd || true
else
  apt-get purge -y -qq fail2ban >/dev/null || true
fi
echo "Fail2ban removed."
