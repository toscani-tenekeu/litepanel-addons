#!/bin/bash
set -euo pipefail
cd /
install -d -m 755 /usr/local/lib/litepanel /usr/local/lib/litepanel/bin /etc/litepanel/path
install -m 755 "$LP_ADDON_DIR/account-path" /usr/local/lib/litepanel/account-path
rhel=0; [ "${LP_FAMILY:-debian}" = rhel ] && rhel=1
if ! command -v git >/dev/null; then
  if [ $rhel = 1 ]; then dnf install -y -q git; else apt-get install -y -qq git >/dev/null; fi
fi
# The client only (a few MB); the database server comes from the MariaDB addon.
if ! command -v mysql >/dev/null && ! command -v mariadb >/dev/null; then
  if [ $rhel = 1 ]; then dnf install -y -q mariadb >/dev/null 2>&1 || echo "database client could not be installed; skipped."
  else apt-get install -y -qq mariadb-client >/dev/null 2>&1 || echo "database client could not be installed; skipped."; fi
fi
/usr/local/lib/litepanel/account-path sync
echo "Accounts now get their PHP, Node.js, Python, Ruby, git and database client in the Terminal."
