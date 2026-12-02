#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
name="${LP_USER}_${LP_INPUT_NAME}"
own "$name" || { echo "Use lowercase letters, digits and _ for the name." >&2; exit 1; }
max=$(num "${LP_LIMIT_MONGODB_DATABASES:-}" 0)   # the package's limit, if it has one
[ "$max" -gt 0 ] || max=$(num "${LP_SETTING_MAX_DATABASES:-}" 10)
if [ "$max" -gt 0 ] && [ "$(dbs_of "$LP_USER" | grep -c . || true)" -ge "$max" ]; then echo "Your package allows $max databases." >&2; exit 1; fi
dbs_of "$LP_USER" | grep -qx "$name" && { echo "$name already exists." >&2; exit 1; }
pass="${LP_INPUT_PASSWORD:-}"; shown=0
if [ -z "$pass" ]; then pass=$(genpass); shown=1; fi
[[ "$pass" =~ ^[A-Za-z0-9]{8,64}$ ]] || { echo "Use 8 to 64 letters and digits for the password." >&2; exit 1; }
LP_DBPASS="$pass" mjs "db0.getSiblingDB('$name').createUser({ user: '$name', pwd: process.env.LP_DBPASS, roles: [{ role: 'readWrite', db: '$name' }, { role: 'dbAdmin', db: '$name' }] })" >/dev/null
install -d -m 700 "$REGD"; echo "$name" >> "$REGD/$LP_USER"
echo "Database $name is ready."
if [ "$shown" = 1 ]; then echo "Connection: mongodb://$name:$pass@127.0.0.1:27017/$name?authSource=$name"; echo "Password: $pass   (shown only once)"
else echo "Connection: mongodb://$name:<password>@127.0.0.1:27017/$name?authSource=$name"; fi
