# Shared by the phpMyAdmin addon scripts.
set -euo pipefail
cd /
BASE=/var/lib/litepanel-pma
WWW=$BASE/www
TMPD=$BASE/tmp
PUSER=lppma
CONF=/etc/nginx/conf.d/litepanel-phpmyadmin.conf
ACME=/var/lib/litepanel-acme
CERTS="$LP_DATA_DIR/certs"
PANEL_TLS=/var/lib/litepanel/tls

host() {
  local h="${LP_SETTING_HOSTNAME:-}"
  [ -n "$h" ] || h="$(hostname -f 2>/dev/null || hostname)"
  echo "${h%.}"
}

detect() {
  if [ "$LP_FAMILY" = rhel ]; then
    POOLD=/etc/php-fpm.d; SVC=php-fpm; SOCK=/run/php-fpm/lp-pma.sock; WEB=nginx; FPM=php-fpm
  else
    local v; v=$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')
    POOLD=/etc/php/$v/fpm/pool.d; SVC=php$v-fpm; SOCK=/run/php/lp-pma.sock; WEB=www-data; FPM=php-fpm$v
  fi
}

# The latest phpMyAdmin release, checked against the SHA-256 phpmyadmin.net publishes next to it.
latest() { curl -fsSL --max-time 30 https://www.phpmyadmin.net/home_page/version.json | php -r 'echo json_decode(stream_get_contents(STDIN), true)["version"] ?? "";'; }

fetch_pma() { # version
  local v=$1 url tmp want got new
  url="https://files.phpmyadmin.net/phpMyAdmin/$v/phpMyAdmin-$v-all-languages.tar.gz"
  tmp=$(mktemp)
  curl -fsSL --proto =https --max-time 300 -o "$tmp" "$url"
  want=$(curl -fsSL --max-time 30 "$url.sha256" | cut -d' ' -f1)
  got=$(sha256sum "$tmp" | cut -d' ' -f1)
  if [ ${#want} -ne 64 ] || [ "$got" != "$want" ]; then rm -f -- "$tmp"; echo "The phpMyAdmin download didn't match its checksum." >&2; return 1; fi
  new="$BASE/www.new"
  rm -rf "$new"; install -d -m 755 "$new"
  tar -xzf "$tmp" -C "$new" --strip-components=1 --no-same-owner
  rm -f -- "$tmp"
  rm -rf "$new/setup" "$new/examples"
  # Keep the secret across updates.
  if [ -f "$WWW/config.inc.php" ]; then cp -p "$WWW/config.inc.php" "$new/config.inc.php"; fi
  rm -rf "$WWW.old"; [ -d "$WWW" ] && mv "$WWW" "$WWW.old"
  mv "$new" "$WWW"; rm -rf "$WWW.old"
  echo "$v" > "$BASE/version"
}

write_config() {
  local f="$WWW/config.inc.php" secret
  if [ ! -f "$f" ]; then
    secret=$(head -c 96 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-32)
    cat > "$f" <<PHP
<?php
// Managed by litePanel (phpMyAdmin addon).
\$cfg['blowfish_secret'] = '$secret';
\$i = 1;
\$cfg['Servers'][\$i]['auth_type'] = 'cookie';
\$cfg['Servers'][\$i]['host'] = 'localhost';
\$cfg['Servers'][\$i]['AllowNoPassword'] = false;
\$cfg['Servers'][\$i]['AllowRoot'] = false;
\$cfg['TempDir'] = '$TMPD';
\$cfg['VersionCheck'] = false;
\$cfg['SendErrorReports'] = 'never';
\$cfg['LoginCookieValidity'] = 3600;
PHP
  fi
  # Server 2: one-click sign-in from the panel (lp-sso.php puts a temporary user in the session).
  if ! grep -q "'signon'" "$f"; then
    cat >> "$f" <<'PHP'
$i = 2;
$cfg['Servers'][$i]['auth_type'] = 'signon';
$cfg['Servers'][$i]['host'] = 'localhost';
$cfg['Servers'][$i]['verbose'] = 'Signed in from the panel';
$cfg['Servers'][$i]['SignonSession'] = 'LPSSO';
$cfg['Servers'][$i]['SignonURL'] = 'lp-sso.php';
$cfg['Servers'][$i]['LogoutURL'] = 'index.php?server=1';
$cfg['ServerDefault'] = 1;
PHP
  fi
  chown root:"$PUSER" "$f"; chmod 640 "$f"
  write_sso
}

# The page behind "Open" on a database: takes a one-time token, signs in, opens the database.
SSOD=$BASE/sso
write_sso() {
  install -d -m 770 -o root -g "$PUSER" "$SSOD"
  cat > "$WWW/lp-sso.php" <<'PHP'
<?php
// Managed by litePanel (phpMyAdmin addon): one-click sign-in with a one-time token.
$t = $_GET['t'] ?? '';
if (!preg_match('/^[A-Za-z0-9]{40}$/', $t)) { http_response_code(400); exit('This sign-in link is not valid. Open the database again from the panel.'); }
$f = '/var/lib/litepanel-pma/sso/' . $t;
$d = is_file($f) ? json_decode((string) file_get_contents($f), true) : null;
@unlink($f);
if (!is_array($d) || ($d['exp'] ?? 0) < time()) { http_response_code(410); exit('This sign-in link has expired. Open the database again from the panel.'); }
session_set_cookie_params(['path' => dirname($_SERVER['SCRIPT_NAME']) . '/', 'secure' => !empty($_SERVER['HTTPS']), 'httponly' => true, 'samesite' => 'Lax']);
session_name('LPSSO');
session_start();
$_SESSION['PMA_single_signon_user'] = $d['user'];
$_SESSION['PMA_single_signon_password'] = $d['pass'];
$_SESSION['PMA_single_signon_host'] = 'localhost';
session_write_close();
header('Location: index.php?route=/database/structure&server=2&db=' . rawurlencode($d['db']));
PHP
  chown root:"$PUSER" "$WWW/lp-sso.php"; chmod 644 "$WWW/lp-sso.php"
}

write_pool() {
  cat > "$POOLD/lp-pma.conf" <<CONF
; Managed by litePanel (phpMyAdmin addon).
[lp-pma]
user = $PUSER
group = $PUSER
listen = $SOCK
listen.owner = $WEB
listen.group = $WEB
listen.mode = 0660
pm = ondemand
pm.max_children = 10
pm.process_idle_timeout = 20s
chdir = $WWW
php_admin_value[open_basedir] = $BASE/:/usr/share/php/:/tmp/
php_admin_value[upload_tmp_dir] = $TMPD
php_admin_value[session.save_path] = $TMPD
php_admin_value[sys_temp_dir] = $TMPD
php_admin_value[upload_max_filesize] = 128M
php_admin_value[post_max_size] = 130M
php_admin_value[memory_limit] = 256M
php_admin_value[max_execution_time] = 300
php_admin_flag[expose_php] = off
CONF
}

# TLS: the panel's own Let's Encrypt certificate when it covers the name, else one of our own.
tls_files() { # prints "cert key" or nothing
  local h; h=$(host)
  if [ -s "$PANEL_TLS/cert.pem" ] && openssl x509 -in "$PANEL_TLS/cert.pem" -noout -checkhost "$h" 2>/dev/null | grep -q 'does match'; then
    echo "$PANEL_TLS/cert.pem $PANEL_TLS/key.pem"
  elif [ -s "$CERTS/$h/fullchain.pem" ]; then
    echo "$CERTS/$h/fullchain.pem $CERTS/$h/privkey.pem"
  fi
}

write_nginx() {
  local h tls="" c k
  h=$(host)
  read -r c k < <(tls_files; echo) || true
  if [ -n "${c:-}" ]; then
    tls="    listen 443 ssl;
    listen [::]:443 ssl;
    ssl_certificate $c;
    ssl_certificate_key $k;
    ssl_protocols TLSv1.2 TLSv1.3;
    if (\$scheme = http) { return 301 https://\$host\$request_uri; }"
  fi
  cat > "$CONF" <<CONF
# Managed by litePanel (phpMyAdmin addon).
server {
    listen 80;
    listen [::]:80;
$tls
    server_name $h;
    client_max_body_size 130m;
    location ^~ /.well-known/acme-challenge/ { root $ACME; default_type text/plain; try_files \$uri =404; }
    location = /phpmyadmin { return 301 /phpmyadmin/; }
    location ^~ /phpmyadmin/ {
        alias $WWW/;
        index index.php;
        location ~ ^/phpmyadmin/(libraries|templates|vendor|sql|tmp)/ { deny all; }
        location ~ \.php$ {
            if (!-f \$request_filename) { return 404; }
            fastcgi_pass unix:$SOCK;
            include fastcgi_params;
            fastcgi_param SCRIPT_FILENAME \$request_filename;
            fastcgi_read_timeout 300;
        }
    }
    location / { return 404; }
}
CONF
}

reload_all() {
  local out
  if ! out=$($FPM -t 2>&1); then echo "$out" >&2; return 1; fi
  systemctl reload "$SVC" 2>/dev/null || systemctl restart "$SVC"
  if ! out=$(nginx -t 2>&1); then echo "$out" >&2; return 1; fi
  systemctl reload nginx
}

resolves() { getent ahosts "$1" >/dev/null 2>&1; }
