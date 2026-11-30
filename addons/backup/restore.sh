#!/bin/bash
# restore.sh <user> <backup file name> <files|db>. Runs in the background.
set -euo pipefail
u=$1
f=$2
what=$3
STORE=/var/backups/litepanel
[[ "$u" =~ ^[a-z][a-z0-9]{2,15}$ ]] || { echo "Invalid account" >&2; exit 1; }
[[ "$f" =~ ^${u}-[0-9]{8}-[0-9]{6}\.tar\.gz$ ]] || { echo "Invalid backup" >&2; exit 1; }
file="$STORE/$u/$f"
[ -f "$file" ] || { echo "No such backup" >&2; exit 1; }
flag="$STORE/$u/.restoring"
tmp=$(mktemp -d)
cleanup() { rm -f -- "${flag:?}"; rm -rf -- "${tmp:?}"; }
trap cleanup EXIT
: > "$flag"

if [ "$what" = files ]; then
  # Unpacked by the account's own user: a link the account planted can't
  # make the restore write anywhere it couldn't write itself.
  runuser -u "$u" -- tar -xzf - -C /home --no-same-owner "$u" < "$file"
else
  if ! tar -xzf "$file" -C "$tmp" databases 2>/dev/null; then echo "This backup has no databases"; exit 0; fi
  for sql in "$tmp"/databases/*.sql; do
    [ -e "$sql" ] || continue
    db=$(basename "$sql" .sql)
    [[ "$db" =~ ^${u}_[a-z0-9_]+$ ]] || continue
    mariadb < "$sql"
    if [ -z "$(mariadb -N -e "SELECT 1 FROM mysql.user WHERE User='$db' AND Host='localhost'")" ]; then
      p=$(head -c 64 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-20)
      mariadb -e "CREATE USER '$db'@'localhost' IDENTIFIED BY '$p'; GRANT ALL PRIVILEGES ON \`$db\`.* TO '$db'@'localhost';"
      echo "$db: its user was created again; set a new password on the Databases page."
    fi
  done
fi
echo "Restore of $f ($what) finished."
