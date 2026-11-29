#!/bin/bash
. "$LP_ADDON_DIR/common.sh"

if [ "$LP_FAMILY" = rhel ]; then
  rpm -q epel-release >/dev/null 2>&1 || dnf install -y -q epel-release
  # fail2ban-server only: the "fail2ban" package would also bring firewalld.
  dnf install -y -q fail2ban-server fail2ban-systemd
else
  apt-get update -qq
  apt-get install -y -qq fail2ban python3-systemd >/dev/null
fi

write_config
systemctl enable fail2ban >/dev/null 2>&1
systemctl restart fail2ban
for _ in 1 2 3 4 5 6 7 8 9 10; do fail2ban-client ping >/dev/null 2>&1 && break; sleep 1; done
fail2ban-client status
