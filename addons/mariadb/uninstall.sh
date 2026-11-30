#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
systemctl disable --now mariadb 2>/dev/null || true
rm -f "$(cnf_path)"
if [ "$LP_FAMILY" = rhel ]; then dnf remove -y -q mariadb-server || true; else apt-get remove -y -qq mariadb-server >/dev/null || true; fi
echo "MariaDB was removed. Its data in /var/lib/mysql was kept."
