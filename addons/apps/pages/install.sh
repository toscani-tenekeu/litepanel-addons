#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; d="$LP_INPUT_DOMAIN"
[ "$LP_INPUT_APP" = "WordPress" ] || { echo "Unknown app." >&2; exit 1; }
root="/home/$u/sites/$d/public"
[ -d "$root" ] || { echo "$d has no website folder. Pick a domain or subdomain (not an alias), with the nginx addon on." >&2; exit 1; }
[ ! -f "$(reg_file "$u" "$d")" ] || { echo "An app is already installed on $d." >&2; exit 1; }
# Only an empty folder, or the "is ready" placeholder.
others=$(find "$root" -mindepth 1 -maxdepth 1 ! -name index.html | head -1)
if [ -n "$others" ] || { [ -f "$root/index.html" ] && ! grep -q 'is ready' "$root/index.html"; }; then
  echo "The folder sites/$d/public isn't empty. Move or delete its files first." >&2; exit 1
fi
email="$LP_INPUT_ADMIN_EMAIL"
[[ "$email" =~ ^[^@\ ]+@[^@\ ]+\.[^@\ ]+$ ]] || { echo "Enter a valid admin email." >&2; exit 1; }
apass="${LP_INPUT_ADMIN_PASSWORD:-}"; shown=0
if [ -z "$apass" ]; then apass=$(genpass 20); shown=1; fi

# 1. WordPress itself, checked against wordpress.org's checksum (cached for a day).
cache="$LP_DATA_DIR/wordpress-latest.tar.gz"
if [ ! -s "$cache" ] || [ -n "$(find "$cache" -mmin +1440)" ]; then
  tmp="$cache.part"
  curl -fsSL --proto =https --max-time 120 -o "$tmp" https://wordpress.org/latest.tar.gz
  want=$(curl -fsSL --proto =https --max-time 30 https://wordpress.org/latest.tar.gz.sha1 | tr -dc 'a-f0-9')
  got=$(sha1sum "$tmp" | cut -d' ' -f1)
  [ -n "$want" ] && [ "$want" = "$got" ] || { echo "The WordPress download didn't match its checksum. Try again." >&2; exit 1; }
  mv -f "$tmp" "$cache"
fi

# 2. A database named like the account's others, so it shows on the Databases page.
db="${u}_wp$(head -c 4 /dev/urandom | od -An -tx1 | tr -d ' \n')"
dbpass=$(genpass 24)
mariadb -e "CREATE DATABASE \`$db\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci; CREATE USER '$db'@'localhost' IDENTIFIED BY '$dbpass'; GRANT ALL PRIVILEGES ON \`$db\`.* TO '$db'@'localhost';"

# 3. Files, unpacked and configured as the account's own user.
if [ -f "$root/index.html" ]; then runuser -u "$u" -- rm -f -- "$root/index.html"; fi
runuser -u "$u" -- tar -xzf - -C "$root" --strip-components=1 < "$cache"
salts=""
for k in AUTH_KEY SECURE_AUTH_KEY LOGGED_IN_KEY NONCE_KEY AUTH_SALT SECURE_AUTH_SALT LOGGED_IN_SALT NONCE_SALT; do
  salts="${salts}define( '$k', '$(genpass 64)' );"$'\n'
done
cfg=$(sed -e "s/database_name_here/$db/" -e "s/username_here/$db/" -e "s/password_here/$dbpass/" \
  -e "/put your unique phrase here/d" "$root/wp-config-sample.php")
cfg=$(printf '%s\n' "$cfg" | awk -v s="$salts" '/^\$table_prefix/ && !done {printf "%s\n", s; done=1} {print}')
printf '%s\n' "$cfg" | runuser -u "$u" -- sh -c 'umask 027; cat > "$1/wp-config.php"' sh "$root"

# 4. WordPress's own installer, through this server's nginx.
scheme=http; port=80
[ -f "/etc/nginx/litepanel/ssl/$d.conf" ] && { scheme=https; port=443; }
res=$(curl -sk --max-time 60 --resolve "$d:$port:127.0.0.1" "$scheme://$d/wp-admin/install.php?step=2" \
  --data-urlencode "weblog_title=$LP_INPUT_TITLE" --data-urlencode "user_name=$LP_INPUT_ADMIN_USER" \
  --data-urlencode "admin_password=$apass" --data-urlencode "admin_password2=$apass" \
  --data-urlencode "pw_weak=1" --data-urlencode "admin_email=$email" --data-urlencode "blog_public=1" || true)
if ! printf '%s' "$res" | grep -qi 'wp-login.php'; then
  echo "WordPress was unpacked, but its installer didn't finish. Open $scheme://$d/wp-admin/install.php to finish it." >&2
fi
install -d -m 700 "$REG"
printf 'app=WordPress\ndomain=%s\nurl=%s://%s/\ndb=%s\n' "$d" "$scheme" "$d" "$db" > "$(reg_file "$u" "$d")"
echo "WordPress is installed on $scheme://$d/"
echo "Sign in at $scheme://$d/wp-admin/ as $LP_INPUT_ADMIN_USER"
if [ "$shown" = 1 ]; then echo "Admin password: $apass   (shown only once)"; fi
