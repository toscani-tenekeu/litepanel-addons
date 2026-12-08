#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
name="${LP_USER}_${LP_INPUT_NAME}"
if ! own "$name"; then echo "Use lowercase letters, digits and _ for the name." >&2; exit 1; fi
max=$(num "${LP_LIMIT_MARIADB_DATABASES:-}" 0)   # the package's limit, if it has one
[ "$max" -gt 0 ] || max=$(num "${LP_SETTING_MAX_DATABASES:-}" 10)
if [ "$max" -gt 0 ] && [ "$(dbs_of "$LP_USER" | wc -l)" -ge "$max" ]; then echo "Your package allows $max databases." >&2; exit 1; fi
if [ -n "$(sql "SELECT 1 FROM information_schema.SCHEMATA WHERE SCHEMA_NAME='$name'")" ]; then echo "$name already exists." >&2; exit 1; fi
pass="${LP_INPUT_PASSWORD:-}"
if [ -z "$pass" ]; then pass=$(genpass); shown=1; else shown=0; fi
if ! check_pass "$pass"; then echo "The password can use letters, digits and !#%+,.:=?@^_~- (8 to 64 characters)." >&2; exit 1; fi
sql "CREATE DATABASE \`$name\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
     CREATE USER '$name'@'localhost' IDENTIFIED BY '$pass';
     GRANT ALL PRIVILEGES ON \`${name//_/\\_}\`.* TO '$name'@'localhost';"
echo "Database $name is ready."
echo "Host: localhost   User: $name"
if [ "$shown" = 1 ]; then echo "Password: $pass   (shown only once)"; fi
