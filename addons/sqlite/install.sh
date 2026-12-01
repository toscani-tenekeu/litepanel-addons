#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
if [ "$LP_FAMILY" = rhel ]; then
  dnf install -y -q sqlite
  command -v php >/dev/null && dnf install -y -q php-pdo >/dev/null 2>&1 || true
else
  apt-get install -y -qq sqlite3 >/dev/null
  if command -v php >/dev/null; then apt-get install -y -qq php-sqlite3 >/dev/null 2>&1 || true; fi
fi
for s in $(systemctl list-units --type=service --no-legend 'php*-fpm*' 2>/dev/null | awk '{print $1}'); do systemctl reload "$s" 2>/dev/null || true; done
engine
