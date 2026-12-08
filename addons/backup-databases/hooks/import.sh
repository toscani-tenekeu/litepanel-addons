#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
wanted databases || exit 0
[ -d "$dir/databases" ] || { echo "databases: not in this backup"; exit 0; }
pick() { [ -z "$sel" ] || [ "$1" = "$sel" ]; }
n=0
if [ -d "$dir/databases/mariadb" ] && command -v mariadb >/dev/null; then
  for f in "$dir"/databases/mariadb/*.sql; do
    [ -e "$f" ] || continue
    db=$(basename "$f" .sql)
    [ "$db" = users ] && continue
    [[ "$db" =~ ^${u}_[a-z0-9_]+$ ]] && pick "$db" || continue
    mariadb < "$f"; n=$((n + 1))
  done
  # Users with their original passwords; only lines about this account's users.
  if [ -s "$dir/databases/mariadb/users.sql" ]; then
    grep -E "^(CREATE USER IF NOT EXISTS|GRANT) " "$dir/databases/mariadb/users.sql" | grep -E "[\`']${u}_[a-z0-9_]*[\`']@" | mariadb || true
  fi
  mariadb -e "FLUSH PRIVILEGES" || true
  # Backups made before 1.0.1 can hold grants on a name pattern.
  ma=/var/lib/litepanel-addons/installed/mariadb
  [ ! -f "$ma/lib.sh" ] || ( . "$ma/lib.sh"; ! declare -F narrow_grants >/dev/null || narrow_grants ) || true
fi
if [ -d "$dir/databases/postgresql" ] && command -v psql >/dev/null; then
  pg() { runuser -u postgres -- psql -X -q -t -A -d postgres -c "$1"; }
  while IFS='|' read -r role hash; do
    [[ "$role" =~ ^${u}_[a-z0-9_]+$ ]] || continue
    [ -n "$(pg "SELECT 1 FROM pg_roles WHERE rolname='$role'")" ] || pg "CREATE ROLE \"$role\" LOGIN" >/dev/null
    [ -n "$hash" ] && pg "ALTER ROLE \"$role\" PASSWORD '${hash//\'/}'" >/dev/null
  done < "$dir/databases/postgresql/roles.txt"
  for f in "$dir"/databases/postgresql/*.dump; do
    [ -e "$f" ] || continue
    db=$(basename "$f" .dump)
    [[ "$db" =~ ^${u}_[a-z0-9_]+$ ]] && pick "$db" || continue
    [ -n "$(pg "SELECT 1 FROM pg_database WHERE datname='$db'")" ] || pg "CREATE DATABASE \"$db\" OWNER \"$db\" ENCODING 'UTF8' TEMPLATE template0" >/dev/null
    runuser -u postgres -- pg_restore --clean --if-exists --no-owner --role="$db" -d "$db" < "$f" 2>/dev/null || true
    n=$((n + 1))
  done
fi
mdata=/var/lib/litepanel-addons/data/mongodb
if [ -d "$dir/databases/mongodb" ] && command -v mongorestore >/dev/null && [ -s "$mdata/admin.pass" ]; then
  cfg=$(mktemp); chmod 600 "$cfg"
  printf 'password: "%s"\n' "$(cat "$mdata/admin.pass")" > "$cfg"
  for f in "$dir"/databases/mongodb/*.archive; do
    [ -e "$f" ] || continue
    db=$(basename "$f" .archive)
    [[ "$db" =~ ^${u}_[a-z0-9_]+$ ]] && pick "$db" || continue
    mongorestore --quiet --config="$cfg" --username=lpadmin --authenticationDatabase=admin --drop --restoreDbUsersAndRoles --nsInclude="$db.*" --archive="$f" 2>/dev/null || echo "mongodb: $db could not be restored" >&2
    install -d -m 700 "$mdata/dbs"; touch "$mdata/dbs/$u"
    grep -qx "$db" "$mdata/dbs/$u" || echo "$db" >> "$mdata/dbs/$u"
    n=$((n + 1))
  done
  rm -f -- "$cfg"
fi
echo "databases: $n restored${sel:+ ($sel)}"
