#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
name="${LP_USER}_${LP_INPUT_NAME}"
if ! own "$name"; then echo "Use lowercase letters, digits and _ for the name." >&2; exit 1; fi
max=$(num "${LP_LIMIT_POSTGRESQL_DATABASES:-}" 0)   # the package's limit, if it has one
[ "$max" -gt 0 ] || max=$(num "${LP_SETTING_MAX_DATABASES:-}" 10)
if [ "$max" -gt 0 ] && [ "$(dbs_of "$LP_USER" | grep -c . || true)" -ge "$max" ]; then echo "Your package allows $max databases." >&2; exit 1; fi
if [ -n "$(sql "SELECT 1 FROM pg_database WHERE datname='$name'")$(sql "SELECT 1 FROM pg_roles WHERE rolname='$name'")" ]; then echo "$name already exists." >&2; exit 1; fi
pass="${LP_INPUT_PASSWORD:-}"
if [ -z "$pass" ]; then pass=$(genpass); shown=1; else shown=0; fi
if ! check_pass "$pass"; then echo "The password can use letters, digits and !#%+,.:=?@^_~- (8 to 64 characters)." >&2; exit 1; fi
sql "CREATE ROLE \"$name\" LOGIN PASSWORD '$pass'" >/dev/null
sql "CREATE DATABASE \"$name\" OWNER \"$name\" ENCODING 'UTF8' TEMPLATE template0" >/dev/null
sql "REVOKE CONNECT, TEMPORARY ON DATABASE \"$name\" FROM PUBLIC" >/dev/null
echo "Database $name is ready."
echo "Host: 127.0.0.1   Port: 5432   User: $name"
if [ "$shown" = 1 ]; then echo "Password: $pass   (shown only once)"; fi
