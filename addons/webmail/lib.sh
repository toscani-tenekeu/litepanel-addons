# Shared by the webmail addon scripts.
set -euo pipefail
cd /
BASE=/var/lib/litepanel-webmail
WWW=$BASE/www
DATA=$BASE/data
WUSER=lpwebmail
CONF=/etc/nginx/conf.d/litepanel-webmail.conf
ACME=/var/lib/litepanel-acme
CERTS="$LP_DATA_DIR/certs"

host() {
  local h="${LP_SETTING_HOSTNAME:-}"
  [ -n "$h" ] || h="webmail.$(hostname -f 2>/dev/null || hostname)"
  echo "${h%.}"
}

detect() {
  if [ "$LP_FAMILY" = rhel ]; then
    POOLD=/etc/php-fpm.d; SVC=php-fpm; SOCK=/run/php-fpm/lp-webmail.sock; WEB=nginx; FPM=php-fpm
  else
    local v; v=$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')
    POOLD=/etc/php/$v/fpm/pool.d; SVC=php$v-fpm; SOCK=/run/php/lp-webmail.sock; WEB=www-data; FPM=php-fpm$v
  fi
}

# Downloads the latest SnappyMail release, checked against GitHub's SHA-256 for it.
fetch_snappymail() { # destination folder
  local api url want tmp got
  api=$(curl -fsSL --max-time 30 https://api.github.com/repos/the-djmaze/snappymail/releases/latest)
  read -r url want < <(printf '%s' "$api" | php -r '
    $d = json_decode(stream_get_contents(STDIN), true);
    foreach ($d["assets"] ?? [] as $a) {
      if (preg_match("/^snappymail-[0-9.]+\\.tar\\.gz$/", $a["name"])) { echo $a["browser_download_url"], " ", preg_replace("/^sha256:/", "", $a["digest"] ?? ""), "\n"; break; }
    }')
  [ -n "${url:-}" ] && [ ${#want} -eq 64 ] || { echo "Could not find the SnappyMail release on GitHub." >&2; return 1; }
  tmp=$(mktemp)
  curl -fsSL --proto =https --max-time 180 -o "$tmp" "$url"
  got=$(sha256sum "$tmp" | cut -d' ' -f1)
  if [ "$got" != "$want" ]; then rm -f -- "$tmp"; echo "The SnappyMail download didn't match its checksum." >&2; return 1; fi
  install -d -m 755 "$1"
  tar -xzf "$tmp" -C "$1" --no-same-owner
  rm -f -- "$tmp"
  echo "$url" | sed 's|.*/snappymail-\(.*\)\.tar\.gz|\1|' > "$BASE/version"
}

write_pool() {
  cat > "$POOLD/lp-webmail.conf" <<CONF
; Managed by litePanel (webmail addon).
[lp-webmail]
user = $WUSER
group = $WUSER
listen = $SOCK
listen.owner = $WEB
listen.group = $WEB
listen.mode = 0660
pm = ondemand
pm.max_children = 10
pm.process_idle_timeout = 20s
chdir = $WWW
php_admin_value[open_basedir] = $BASE/:/dev/urandom
php_admin_value[upload_tmp_dir] = $DATA/tmp
php_admin_value[session.save_path] = $DATA/tmp
php_admin_value[sys_temp_dir] = $DATA/tmp
php_admin_value[upload_max_filesize] = 25M
php_admin_value[post_max_size] = 26M
php_admin_value[memory_limit] = 256M
php_admin_flag[expose_php] = off
CONF
}

write_nginx() {
  local h; h=$(host)
  local tls=""
  if [ -s "$CERTS/$h/fullchain.pem" ]; then
    tls="    listen 443 ssl;
    listen [::]:443 ssl;
    ssl_certificate $CERTS/$h/fullchain.pem;
    ssl_certificate_key $CERTS/$h/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    if (\$scheme = http) { return 301 https://\$host\$request_uri; }"
  fi
  cat > "$CONF" <<CONF
# Managed by litePanel (webmail addon).
server {
    listen 80;
    listen [::]:80;
$tls
    server_name $h;
    root $WWW;
    index index.php;
    client_max_body_size 26m;
    location ^~ /.well-known/acme-challenge/ { root $ACME; default_type text/plain; try_files \$uri =404; }
    location ^~ /data { deny all; }
    location ~ /\. { deny all; }
    location ~ \.php$ {
        try_files \$uri =404;
        fastcgi_pass unix:$SOCK;
        include fastcgi_params;
        fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
        fastcgi_read_timeout 120;
    }
    location / { try_files \$uri \$uri/ /index.php?\$args; }
}
CONF
}

# Every domain signs in through this server's IMAP and SMTP, over TLS (self-signed is fine locally).
write_snappy_config() {
  local d="$DATA/_data_/_default_"
  install -d -m 700 -o "$WUSER" -g "$WUSER" "$d" "$d/domains" "$d/configs"
  cat > "$d/domains/default.json" <<JSON
{
  "IMAP": { "host": "127.0.0.1", "port": 993, "type": 1, "timeout": 300, "shortLogin": false, "lowerLogin": true,
            "ssl": { "verify_peer": false, "verify_peer_name": false, "allow_self_signed": true } },
  "SMTP": { "host": "127.0.0.1", "port": 465, "type": 1, "timeout": 60, "shortLogin": false, "lowerLogin": true, "useAuth": true,
            "setSender": false, "usePhpMail": false,
            "ssl": { "verify_peer": false, "verify_peer_name": false, "allow_self_signed": true } },
  "Sieve": { "enabled": false, "host": "127.0.0.1", "port": 4190, "type": 0 },
  "whiteList": ""
}
JSON
  # Domains SnappyMail ships for public providers would let people use it as an open client.
  find "$d/domains" -maxdepth 1 -type f ! -name default.json -delete
  local ini="$d/configs/application.ini"
  if [ -f "$ini" ]; then
    sed -i 's/^allow_admin_panel = .*/allow_admin_panel = Off/' "$ini"
    grep -q '^allow_admin_panel' "$ini" || printf '\n[security]\nallow_admin_panel = Off\n' >> "$ini"
  fi
  chown -R "$WUSER:$WUSER" "$d"
}

reload_all() {
  local out
  if ! out=$($FPM -t 2>&1); then echo "$out" >&2; return 1; fi
  systemctl reload "$SVC" 2>/dev/null || systemctl restart "$SVC"
  if ! out=$(nginx -t 2>&1); then echo "$out" >&2; return 1; fi
  systemctl reload nginx
}

resolves() { getent ahosts "$1" >/dev/null 2>&1; }
