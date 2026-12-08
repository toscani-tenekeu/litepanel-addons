#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
if [ "$LP_FAMILY" = rhel ]; then
  dnf install -y -q mariadb-server >/dev/null
else
  apt-get update -qq
  apt-get install -y -qq mariadb-server >/dev/null
fi
write_cnf
systemctl enable mariadb >/dev/null 2>&1
systemctl restart mariadb
# Remove the test database and anonymous users some versions ship with.
sql "DELETE FROM mysql.global_priv WHERE User=''; DROP DATABASE IF EXISTS test; FLUSH PRIVILEGES;" 2>/dev/null || true
narrow_grants
mariadb --version
