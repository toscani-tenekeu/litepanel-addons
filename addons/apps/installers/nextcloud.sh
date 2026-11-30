# Nextcloud: download.nextcloud.com's latest release (SHA-256 published next to it), then occ.
url=https://download.nextcloud.com/server/releases/latest.tar.bz2
file=$(fetch_checked "$url" "$(curl -fsSL --max-time 30 "$url.sha256" | awk '$2 ~ /latest\.tar\.bz2$/ {print $1}')" nextcloud-latest.tar.bz2) || fail "Could not download Nextcloud."
new_db nc
as_user tar -xjf - -C "$root" --strip-components=1 < "$file"
data="/home/$U/sites/$d/nextcloud-data"; EXTRA="$data"
as_user mkdir -p "$data"; chmod 770 "$data"
out=$(cd "$root" && php_user occ maintenance:install -n --database=mysql --database-host=localhost --database-name="$DB" \
    --database-user="$DB" --database-pass="$DBPASS" --admin-user="$auser" --admin-pass="$apass" --admin-email="$email" \
    --data-dir="$data" 2>&1) || { fail "Nextcloud's installer didn't finish. $(printf '%s' "$out" | grep -v '^\s*$' | tail -4)"; }
( cd "$root" && php_user occ config:system:set trusted_domains 1 --value="$d" >/dev/null && \
  php_user occ config:system:set overwrite.cli.url --value="$scheme://$d" >/dev/null && \
  php_user occ background:cron >/dev/null ) || true
VERSION=$(cd "$root" && php_user occ status --output=json 2>/dev/null | php -r 'echo json_decode(stream_get_contents(STDIN), true)["versionstring"] ?? "";')
ADMIN_PATH=""
