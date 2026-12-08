#!/bin/bash
# One-click sign-in to one database: a temporary MariaDB user that can only use it and
# disappears after 8 hours, handed to phpMyAdmin through a one-time token (60 s).
. "$LP_ADDON_DIR/lib.sh"
db="$LP_ROW_ID"
[[ "$db" =~ ^${LP_USER}_[a-z0-9_]{1,32}$ ]] || { echo "Not your database." >&2; exit 1; }
q() { mariadb --protocol=socket -uroot -N -B -e "$1"; }
[ -n "$(q "SELECT 1 FROM information_schema.SCHEMATA WHERE SCHEMA_NAME='$db'")" ] || { echo "Database not found." >&2; exit 1; }
rnd() { head -c 64 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-"$1"; }
u="lpsso_$(rnd 10 | tr 'A-Z' 'a-z')"; pw=$(rnd 32); tok=$(rnd 40)
q "CREATE USER '$u'@'localhost' IDENTIFIED BY '$pw'; GRANT ALL PRIVILEGES ON \`${db//_/\\_}\`.* TO '$u'@'localhost';"
systemd-run --quiet --collect --on-active=8h --unit="lp-pmasso-$u" \
  /usr/bin/mariadb --protocol=socket -uroot -e "DROP USER IF EXISTS '$u'@'localhost'" >/dev/null 2>&1 || true
install -d -m 770 -o root -g "$PUSER" "$SSOD"
umask 027
printf '{"user":"%s","pass":"%s","db":"%s","exp":%s}' "$u" "$pw" "$db" "$(( $(date +%s) + 60 ))" > "$SSOD/$tok"
chown root:"$PUSER" "$SSOD/$tok"
h=$(host); scheme=http; [ -n "$(tls_files)" ] && scheme=https
echo "$scheme://$h/phpmyadmin/lp-sso.php?t=$tok"
