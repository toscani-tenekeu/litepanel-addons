#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
if [ "$LP_FAMILY" = rhel ]; then
  dnf install -y -q postgresql-server postgresql
  [ -f /var/lib/pgsql/data/PG_VERSION ] || postgresql-setup --initdb >/dev/null
else
  apt-get update -qq
  apt-get install -y -qq postgresql >/dev/null
fi
systemctl enable postgresql >/dev/null 2>&1
systemctl restart postgresql
for _ in $(seq 1 30); do sql 'SELECT 1' >/dev/null 2>&1 && break; sleep 1; done
# Only this server, and passwords (scram) for accounts' users over 127.0.0.1.
sql "ALTER SYSTEM SET listen_addresses = 'localhost'" >/dev/null
sql "ALTER SYSTEM SET password_encryption = 'scram-sha-256'" >/dev/null
hba=$(hba_file)
if ! grep -q 'litePanel' "$hba"; then
  tmp=$(mktemp)
  { echo "# litePanel: accounts' database users sign in with a password over 127.0.0.1."
    echo "host    all    all    127.0.0.1/32    scram-sha-256"
    echo "host    all    all    ::1/128         scram-sha-256"
    cat "$hba"; } > "$tmp"
  cat "$tmp" > "$hba"; rm -f "$tmp"
fi
systemctl restart postgresql
for _ in $(seq 1 30); do sql 'SELECT 1' >/dev/null 2>&1 && break; sleep 1; done
# Nobody but a database's owner may connect to it.
sql "REVOKE CONNECT ON DATABASE postgres FROM PUBLIC" >/dev/null 2>&1 || true
engine
