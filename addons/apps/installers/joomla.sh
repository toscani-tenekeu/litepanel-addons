# Joomla: the latest full package from GitHub (SHA-256 from GitHub), then Joomla's command-line installer.
read -r url sum < <(gh_asset joomla/joomla-cms '^Joomla_[0-9.]+-Stable-Full_Package\.tar\.gz$'; echo)
[ -n "${url:-}" ] && [ ${#sum} -eq 64 ] || fail "Could not find the latest Joomla release."
file=$(fetch_checked "$url" "$sum" joomla-latest.tar.gz) || fail "Could not download Joomla."
new_db jm
as_user tar -xzf - -C "$root" < "$file"
out=$(cd "$root" && php_user installation/joomla.php install -n --site-name="$title" --admin-user="$auser" --admin-username="$auser" \
    --admin-password="$apass" --admin-email="$email" --db-type=mysqli --db-host=localhost --db-user="$DB" --db-pass="$DBPASS" \
    --db-name="$DB" --db-prefix="jm$(genpass 4 | tr 'A-Z' 'a-z')_" --db-encryption=0 2>&1) || { fail "Joomla's installer didn't finish. $(printf '%s' "$out" | grep -v '^\s*$' | tail -4)"; }
runuser -u "$U" -- rm -rf -- "$root/installation"
VERSION=$(echo "$url" | sed -n 's/.*Joomla_\([0-9.]*\)-Stable.*/\1/p')
ADMIN_PATH="administrator/"
