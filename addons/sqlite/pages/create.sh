#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
n="${LP_INPUT_NAME:-}"
[[ "$n" =~ ^[a-z0-9_-]{1,40}$ ]] || { echo "Use lowercase letters, digits, - and _ for the name." >&2; exit 1; }
f="/home/$LP_USER/databases/$n.sqlite"
! as_user test -e "$f" || { echo "databases/$n.sqlite already exists." >&2; exit 1; }
as_user mkdir -p "/home/$LP_USER/databases"
as_user chmod 750 "/home/$LP_USER/databases"
as_user sqlite3 "$f" "PRAGMA journal_mode=WAL; CREATE TABLE IF NOT EXISTS _created (at TEXT); DROP TABLE _created;" >/dev/null
echo "Database databases/$n.sqlite is ready."
echo "Path: $f"
