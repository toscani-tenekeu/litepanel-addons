#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
wanted databases || exit 0
n=0
# MariaDB / MySQL: each database with its tables, routines and events, and its users.
if command -v mariadb >/dev/null && mariadb -N -e "SELECT 1" >/dev/null 2>&1; then
  dump=$(command -v mariadb-dump || command -v mysqldump)
  mkdir -p "$dir/databases/mariadb"
  for db in $(mariadb -N -B -e "SELECT SCHEMA_NAME FROM information_schema.SCHEMATA WHERE SCHEMA_NAME LIKE '${u}\\_%'"); do
    "$dump" --single-transaction --quick --routines --triggers --events --databases "$db" > "$dir/databases/mariadb/$db.sql"
    n=$((n + 1))
  done
  : > "$dir/databases/mariadb/users.sql"
  for usr in $(mariadb -N -B -e "SELECT DISTINCT User FROM mysql.user WHERE User LIKE '${u}\\_%'"); do
    for host in $(mariadb -N -B -e "SELECT Host FROM mysql.user WHERE User='$usr'"); do
      mariadb -N -B -r -e "SHOW CREATE USER '$usr'@'$host'" | sed 's/^CREATE USER /CREATE USER IF NOT EXISTS /; s/$/;/' >> "$dir/databases/mariadb/users.sql"
      mariadb -N -B -r -e "SHOW GRANTS FOR '$usr'@'$host'" | sed 's/$/;/' >> "$dir/databases/mariadb/users.sql"
    done
  done
fi
# PostgreSQL: each database (custom format) and the roles with their password hashes.
if command -v psql >/dev/null && runuser -u postgres -- psql -X -tAc "SELECT 1" >/dev/null 2>&1; then
  mkdir -p "$dir/databases/postgresql"
  pg() { runuser -u postgres -- psql -X -q -t -A -d postgres -c "$1"; }
  for db in $(pg "SELECT datname FROM pg_database WHERE datname LIKE '${u}\\_%'"); do
    runuser -u postgres -- pg_dump -Fc "$db" > "$dir/databases/postgresql/$db.dump"
    n=$((n + 1))
  done
  pg "SELECT rolname || '|' || coalesce(rolpassword, '') FROM pg_authid WHERE rolname LIKE '${u}\\_%'" > "$dir/databases/postgresql/roles.txt"
fi
# MongoDB: each database of the account with its users.
mdata=/var/lib/litepanel-addons/data/mongodb
if command -v mongodump >/dev/null && [ -s "$mdata/admin.pass" ] && [ -s "$mdata/dbs/$u" ]; then
  mkdir -p "$dir/databases/mongodb"
  cfg=$(mktemp); chmod 600 "$cfg"
  printf 'password: "%s"\n' "$(cat "$mdata/admin.pass")" > "$cfg"
  while read -r db; do
    [[ "$db" =~ ^${u}_[a-z0-9_]+$ ]] || continue
    mongodump --quiet --config="$cfg" --username=lpadmin --authenticationDatabase=admin --db="$db" --dumpDbUsersAndRoles --archive="$dir/databases/mongodb/$db.archive" 2>/dev/null \
      && n=$((n + 1)) || echo "mongodb: $db could not be saved" >&2
  done < "$mdata/dbs/$u"
  rm -f -- "$cfg"
  cp "$mdata/dbs/$u" "$dir/databases/mongodb/list"
fi
echo "databases: $n saved"
