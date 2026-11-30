#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
if [ "$LP_FAMILY" = rhel ]; then
  rpm -q epel-release >/dev/null 2>&1 || dnf install -y -q epel-release
  dnf install -y -q pdns pdns-backend-sqlite sqlite
else
  apt-get update -qq
  # Do not let the package start PowerDNS with its default config.
  own_policy=0
  if [ ! -e /usr/sbin/policy-rc.d ]; then printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d; chmod +x /usr/sbin/policy-rc.d; own_policy=1; fi
  apt-get install -y -qq pdns-server pdns-backend-sqlite3 sqlite3 >/dev/null || { [ "$own_policy" = 1 ] && rm -f /usr/sbin/policy-rc.d; exit 1; }
  if [ "$own_policy" = 1 ]; then rm -f /usr/sbin/policy-rc.d; fi
fi
install -d -m 750 -o "$(pdns_user)" -g "$(pdns_user)" "$DBDIR"
if [ ! -s "$DB" ]; then
  schema=$(find /usr/share -name 'schema.sqlite3.sql' 2>/dev/null | head -1)
  [ -n "$schema" ] || { echo "PowerDNS SQLite schema not found" >&2; exit 1; }
  runuser -u "$(pdns_user)" -- sqlite3 "$DB" < "$schema"
fi
write_conf
systemctl enable pdns >/dev/null 2>&1
systemctl restart pdns
sleep 1
systemctl is-active pdns
# Zones for domains that existed before this addon.
while read -r name kind parent user status; do
  [ -n "${name:-}" ] || continue
  case "$kind" in domain|alias) make_zone "$name" ;; esac
done < <(litepanel domains)
echo "PowerDNS answers on $(listen_addrs):53"
check_ns1
