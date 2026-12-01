# Shared by the nginx addon scripts.
set -euo pipefail

SITES=/etc/nginx/litepanel/sites
SNIP=/etc/nginx/litepanel
ACME=/var/lib/litepanel-acme
REG="$LP_DATA_DIR/sites"        # sites/<domain> holds "<user> <kind>"
ALIASES="$LP_DATA_DIR/aliases"  # aliases/<domain>/<alias>
SUSP="$LP_DATA_DIR/suspended"   # suspended/<user>

web_user() { if [ "$LP_FAMILY" = rhel ]; then echo nginx; else echo www-data; fi; }

ensure_dirs() {
  install -d -m 755 "$SNIP" "$SITES" "$SNIP/php" "$SNIP/ssl" "$SNIP/app" /var/log/nginx/litepanel "$ACME"
  install -d -m 700 "$REG" "$ALIASES" "$SUSP"
}

write_global() {
  local mb="${LP_SETTING_MAX_UPLOAD_MB:-64}"
  case "$mb" in ''|*[!0-9]*) mb=64 ;; esac
  cat > /etc/nginx/conf.d/litepanel.conf <<CONF
# Managed by litePanel (nginx addon).
server_tokens off;
client_max_body_size ${mb}m;
include /etc/nginx/litepanel/sites/*.conf;
CONF
}

# Creates the site folder with a placeholder page, owned by the account.
make_site_dir() { # domain user [kind]
  local d=$1 u=$2 kind=${3:-domain} base="/home/$2/sites"
  id "$u" >/dev/null 2>&1 || return 0
  install -d -m 711 -o "$u" -g "$u" "$base"
  install -d -m 755 -o "$u" -g "$u" "$base/$d" "$base/$d/public"
  if [ -z "$(ls -A "$base/$d/public")" ]; then
    cat > "$base/$d/public/index.html" <<HTML
<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>$d</title>
<style>body{font:16px/1.5 system-ui,sans-serif;display:grid;place-items:center;min-height:100vh;margin:0;background:#f6f7f9;color:#15181d}main{text-align:center;padding:24px}h1{font-size:24px;margin:0 0 8px}p{color:#68707c;margin:0}</style>
</head><body><main><h1>$d is ready</h1><p>Upload your website to replace this page.</p></main></body></html>
HTML
    chown "$u:$u" "$base/$d/public/index.html"
  fi
  # public_html, like other panels: a link in the home folder to the first website's folder.
  if [ "$kind" = domain ] && [ ! -e "/home/$u/public_html" ] && [ ! -L "/home/$u/public_html" ]; then
    runuser -u "$u" -- ln -s "sites/$d/public" "/home/$u/public_html" 2>/dev/null || true
  fi
  if command -v selinuxenabled >/dev/null 2>&1 && selinuxenabled; then
    chcon -R -t httpd_sys_rw_content_t "$base" 2>/dev/null || true
  fi
}

render() { # domain
  local d=$1 user kind names root conf
  [ -f "$REG/$d" ] || return 0
  read -r user kind < "$REG/$d"
  names="$d"
  if [ -d "$ALIASES/$d" ]; then
    for a in "$ALIASES/$d"/*; do if [ -e "$a" ]; then names="$names $(basename "$a")"; fi; done
  fi
  # www.<name> too (the DNS addon makes that record), unless it is a site of its own.
  local n
  for n in $names; do
    case "$n" in www.*) continue ;; esac
    case " $names " in *" www.$n "*) continue ;; esac
    [ -f "$REG/www.$n" ] || names="$names www.$n"
  done
  root="/home/$user/sites/$d/public"
  conf="$SITES/$d.conf"
  if [ -e "$SUSP/$user" ]; then
    cat > "$conf.new" <<CONF
# Managed by litePanel (nginx addon): account suspended.
server {
    listen 80;
    listen [::]:80;
    server_name $names;
    location ^~ /.well-known/acme-challenge/ { root $ACME; default_type text/plain; try_files \$uri =404; }
    include $SNIP/ssl/$d[.]conf;
    location / {
        default_type text/html;
        return 403 '<!doctype html><title>Suspended</title><body style="font:16px system-ui,sans-serif;text-align:center;padding:15vh 16px"><h1>This website is suspended</h1><p>Please contact your hosting provider.</p></body>';
    }
}
CONF
  elif [ -f "$SNIP/app/$d.conf" ]; then
    # A Node.js or Python app answers for this site (written by the "Node.js and Python apps" addon).
    cat > "$conf.new" <<CONF
# Managed by litePanel (nginx addon): this site is an app. Changes here are overwritten.
server {
    listen 80;
    listen [::]:80;
    server_name $names;
    access_log /var/log/nginx/litepanel/$d.access.log;
    error_log /var/log/nginx/litepanel/$d.error.log warn;

    location ^~ /.well-known/acme-challenge/ { root $ACME; default_type text/plain; try_files \$uri =404; }
    include $SNIP/ssl/$d[.]conf;
    location / { include $SNIP/app/$d.conf; }
}
CONF
  else
    cat > "$conf.new" <<CONF
# Managed by litePanel (nginx addon). Changes here are overwritten.
server {
    listen 80;
    listen [::]:80;
    server_name $names;
    root $root;
    index index.php index.html index.htm;
    access_log /var/log/nginx/litepanel/$d.access.log;
    error_log /var/log/nginx/litepanel/$d.error.log warn;

    location ^~ /.well-known/acme-challenge/ { root $ACME; default_type text/plain; try_files \$uri =404; }
    include $SNIP/ssl/$d[.]conf;
    include $SNIP/php/$user[.]conf;
    location ~ \.php$ { return 403; }
    location ~ /\.(?!well-known) { deny all; }
    location / { try_files \$uri \$uri/ @lp_front; }
    location @lp_front {
        include $SNIP/php/$user-front[.]conf;
        return 404;
    }
}
CONF
  fi
  mv -f "$conf.new" "$conf"
}

sites_of() { # user
  local f
  for f in "$REG"/*; do [ -e "$f" ] || continue; read -r u _ < "$f"; [ "$u" = "$1" ] && basename "$f"; done
  return 0
}

# Checks the whole config and reloads nginx. On failure, prints the error.
apply() {
  local out
  if ! out=$(nginx -t 2>&1); then
    echo "$out" >&2
    return 1
  fi
  systemctl reload nginx 2>/dev/null || systemctl restart nginx
}
