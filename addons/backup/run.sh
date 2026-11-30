#!/bin/bash
# Backs up one account, or all: run.sh <user|--all>. Runs outside the panel (timer or systemd-run).
set -euo pipefail
. /etc/litepanel/backup.conf
STORE=/var/backups/litepanel
members() { getent group litepanel-users | cut -d: -f4 | tr ',' '\n' | sed '/^$/d'; }
dumper() { command -v mariadb-dump || command -v mysqldump || true; }

one() {
  local u=$1 ts out work dump
  [[ "$u" =~ ^[a-z][a-z0-9]{2,15}$ ]] || return 0
  id "$u" >/dev/null 2>&1 || return 0
  install -d -m 700 "$STORE" "$STORE/$u"
  exec 9>"$STORE/$u/.lock"
  flock -n 9 || { echo "$u: a backup is already running"; return 0; }
  ts=$(date +%Y%m%d-%H%M%S)
  out="$STORE/$u/$u-$ts.tar.gz"
  work=$(mktemp -d "$STORE/.work-$u-XXXXXX")
  : > "$STORE/$u/.running"
  mkdir -p "$work/databases"
  dump=$(dumper)
  if [ -n "$dump" ] && command -v mariadb >/dev/null; then
    for db in $(mariadb -N -B -e "SELECT SCHEMA_NAME FROM information_schema.SCHEMATA WHERE SCHEMA_NAME LIKE '${u}\\_%'" 2>/dev/null || true); do
      "$dump" --single-transaction --routines --triggers --databases "$db" > "$work/databases/$db.sql"
    done
  fi
  echo "user=$u date=$ts host=$(hostname)" > "$work/meta.txt"
  # tar exits 1 when a file changed while it was read; the backup is still usable.
  tar -czf "$out.part" --warning=no-file-changed -C /home --exclude="$u/tmp" --exclude="$u/backups" "$u" -C "$work" databases meta.txt || [ $? -eq 1 ]
  mv "$out.part" "$out"
  chmod 600 "$out"
  rm -rf -- "${work:?}"
  rm -f -- "${STORE:?}/${u:?}/.running"
  # Keep the newest KEEP backups.
  ls -1t "$STORE/$u/$u"-*.tar.gz 2>/dev/null | tail -n +$((KEEP + 1)) | xargs -r rm -f --
  echo "$u: $(du -h "$out" | cut -f1)"
  if [ "$REMOTE" = 1 ] && [ -n "$REMOTE_HOST" ] && [ -n "$REMOTE_USER" ]; then
    local opts=(-i "$KEY" -P "$REMOTE_PORT" -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o "UserKnownHostsFile=$(dirname "$KEY")/known_hosts")
    if sftp "${opts[@]}" -b - "$REMOTE_USER@$REMOTE_HOST" >/dev/null 2>&1 <<SFTP
-mkdir $REMOTE_PATH
-mkdir $REMOTE_PATH/$u
put $out $REMOTE_PATH/$u/
SFTP
    then echo "$u: copied to $REMOTE_HOST"; else echo "$u: copy to $REMOTE_HOST failed" >&2; fi
  fi
}

if [ "${1:-}" = "--all" ]; then
  for u in $(members); do one "$u" || echo "$u: backup failed" >&2; done
else
  one "$1"
fi
