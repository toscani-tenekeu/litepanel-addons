# Grav (no database): the latest "grav-admin" package from GitHub (SHA-256 from GitHub), then its first admin user.
read -r url sum < <(gh_asset getgrav/grav '^grav-admin-v[0-9.]+\.zip$'; echo)
[ -n "${url:-}" ] && [ ${#sum} -eq 64 ] || fail "Could not find the latest Grav release."
file=$(fetch_checked "$url" "$sum" grav-admin-latest.zip) || fail "Could not download Grav."
tmpd=$(runuser -u "$U" -- mktemp -d "/home/$U/tmp/grav.XXXXXX")
zipc=$(user_copy "$file"); as_user unzip -q -o "$zipc" -d "$tmpd"; rm -f -- "$zipc"
as_user sh -c 'cp -a "$1"/grav-admin/. "$2"/' sh "$tmpd" "$root"
runuser -u "$U" -- rm -rf -- "$tmpd"
out=$(cd "$root" && php_user bin/plugin login new-user -u "$auser" -p "$apass" -e "$email" -P b -N "$auser" -t "Administrator" 2>&1) || { fail "Grav's admin user could not be created. $(printf '%s' "$out" | grep -v '^\s*$' | tail -4)"; }
VERSION=$(echo "$url" | sed -n 's/.*grav-admin-v\([0-9.]*\)\.zip/\1/p')
ADMIN_PATH="admin"
