# WordPress: wordpress.org's latest release (SHA-1 from wordpress.org), then its own web installer.
file=$(fetch_checked https://wordpress.org/latest.tar.gz "$(curl -fsSL --proto =https --max-time 30 https://wordpress.org/latest.tar.gz.sha1 | tr -dc 'a-f0-9')" wordpress-latest.tar.gz) || fail "Could not download WordPress."
new_db wp
as_user tar -xzf - -C "$root" --strip-components=1 < "$file"
salts=""
for k in AUTH_KEY SECURE_AUTH_KEY LOGGED_IN_KEY NONCE_KEY AUTH_SALT SECURE_AUTH_SALT LOGGED_IN_SALT NONCE_SALT; do
  salts="${salts}define( '$k', '$(genpass 64)' );"$'\n'
done
cfg=$(as_user cat "$root/wp-config-sample.php" | sed -e "s/database_name_here/$DB/" -e "s/username_here/$DB/" -e "s/password_here/$DBPASS/" \
  -e "/put your unique phrase here/d")
cfg=$(printf '%s\n' "$cfg" | awk -v s="$salts" '/^\$table_prefix/ && !done {printf "%s\n", s; done=1} {print}')
printf '%s\n' "$cfg" | runuser -u "$U" -- sh -c 'umask 027; cat > "$1/wp-config.php"' sh "$root"
res=$(local_curl "$d" "/wp-admin/install.php?step=2" \
  --data-urlencode "weblog_title=$title" --data-urlencode "user_name=$auser" \
  --data-urlencode "admin_password=$apass" --data-urlencode "admin_password2=$apass" \
  --data-urlencode "pw_weak=1" --data-urlencode "admin_email=$email" --data-urlencode "blog_public=1" || true)
printf '%s' "$res" | grep -qi 'wp-login.php' || fail "WordPress's installer didn't finish."
VERSION=$(as_user cat "$root/wp-includes/version.php" | sed -n "s/^\$wp_version = '\(.*\)';/\1/p")
ADMIN_PATH="wp-admin/"
