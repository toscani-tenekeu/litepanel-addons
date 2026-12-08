# Shared by the nginx addon scripts.
set -euo pipefail

SITES=/etc/nginx/litepanel/sites
SNIP=/etc/nginx/litepanel
ACME=/var/lib/litepanel-acme
REG="$LP_DATA_DIR/sites"        # sites/<domain> holds "<user> <kind>"
ALIASES="$LP_DATA_DIR/aliases"  # aliases/<domain>/<alias>
SUSP="$LP_DATA_DIR/suspended"   # suspended/<user>
BWBLOCK="$LP_DATA_DIR/bandwidth/blocked"  # blocked/<user>: the month the limit was reached (see bandwidth.sh)
DOCROOT="$LP_DATA_DIR/docroot"  # docroot/<domain>: the folder the account picked on the Websites page (default: public)
ROOTS="$LP_DATA_DIR/roots"      # roots/<domain>: the folder nginx serves, as drawn (Apache and LiteSpeed read it)
SPA="$LP_DATA_DIR/spa"          # spa/<domain>: unknown paths get /index.html (single-page apps)

web_user() { if [ "$LP_FAMILY" = rhel ]; then echo nginx; else echo www-data; fi; }

# A site's files are about to be deleted: if the LiteSpeed addon is installed and holding this
# website's folder in place (so it cannot be swapped while served), let go of that hold first,
# or the deletion is refused ("Device or resource busy").
LITESPEED_DIR=/var/lib/litepanel-addons/installed/litespeed
LITESPEED_DATA=/var/lib/litepanel-addons/data/litespeed
release_litespeed_hold() { # user domain
  [ -x "$LITESPEED_DIR/lib.sh" ] || return 0
  [ -f "$LITESPEED_DATA/sites/$2" ] || return 0
  ( export LP_ADDON_DIR="$LITESPEED_DIR" LP_DATA_DIR="$LITESPEED_DATA"
    . "$LITESPEED_DIR/lib.sh"
    release_domain_pins "$1" "$2" ) || true
}

ensure_dirs() {
  install -d -m 755 "$SNIP" "$SITES" "$SNIP/php" "$SNIP/ssl" "$SNIP/app" "$SNIP/extra" /var/log/nginx/litepanel "$ACME"
  install -d -m 700 "$REG" "$ALIASES" "$SUSP" "$DOCROOT" "$SPA"
  install -d -m 755 "$ROOTS"
  write_logrotate
}

# Site logs: one file per day, kept 31 days (visitor statistics read them).
write_logrotate() {
  cat > /etc/logrotate.d/litepanel-sites <<'ROT'
# Managed by litePanel (nginx addon).
/var/log/nginx/litepanel/*.log {
    daily
    rotate 31
    missingok
    notifempty
    compress
    delaycompress
    dateext
    dateyesterday
    sharedscripts
    postrotate
        [ -s /run/nginx.pid ] && kill -USR1 "$(cat /run/nginx.pid)" || true
    endscript
}
ROT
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

# Creates the site folder with a placeholder page. Everything inside the home is done as the account's own
# user, never as root: a link the account put there can only lead where it may already write.
make_site_dir() { # domain user [kind]
  local d=$1 u=$2 kind=${3:-domain} base="/home/$2/sites"
  id "$u" >/dev/null 2>&1 || return 0
  # The last part makes public_html, like other panels: a link in the home to the first website's folder.
  if ! runuser -u "$u" -- sh -c '
    cd / || exit 1
    umask 022
    d=$1 u=$2 kind=$3 base=/home/$2/sites
    mkdir -p -- "$base/$d/public" && chmod 711 -- "$base" && chmod 755 -- "$base/$d" "$base/$d/public" || exit 1
    if [ -z "$(ls -A "$base/$d/public")" ]; then cat > "$base/$d/public/index.html" && chmod 644 -- "$base/$d/public/index.html" || exit 1; fi
    if [ "$kind" = domain ] && [ ! -e "/home/$u/public_html" ] && [ ! -L "/home/$u/public_html" ]; then
      ln -s "sites/$d/public" "/home/$u/public_html" 2>/dev/null || true
    fi
  ' sh "$d" "$u" "$kind" <<HTML
<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>$d</title>
<style>body{font:16px/1.5 system-ui,sans-serif;display:grid;place-items:center;min-height:100vh;margin:0;background:#f6f7f9;color:#15181d}main{text-align:center;padding:24px}h1{font-size:24px;margin:0 0 8px}p{color:#68707c;margin:0}</style>
</head><body><main><h1>$d is ready</h1><p>Upload your website to replace this page.</p></main></body></html>
HTML
  then
    # One account's folders must not stop the work for the others.
    echo "Could not prepare the website folder of $d in the home of $u. Check what is at sites/$d there." >&2
    return 0
  fi
  if command -v selinuxenabled >/dev/null 2>&1 && selinuxenabled; then
    runuser -u "$u" -- chcon -R -t httpd_sys_rw_content_t "$base" 2>/dev/null || true
  fi
}

# The PHP snippet a site uses: the account's own ("alice"), or the PHP addon's
# choice for this domain ("alice-8.2", written in $SNIP/php/by-domain/<domain>).
php_snip() { # user domain
  local f="$SNIP/php/by-domain/$2" v
  if [ -s "$f" ]; then
    v=$(head -c 40 "$f")
    if [[ "$v" =~ ^$1-[0-9]\.[0-9]+$ ]]; then echo "$v"; return 0; fi
  fi
  echo "$1"
}

# ---- document root: a folder of the site (public, public/public for Laravel, public/dist...) or of the home
# Turns a choice into the absolute folder nginx serves, or fails. Relative choices are inside the site
# folder (/home/<user>/sites/<domain>/); "~/x" and "/home/<user>/x" are inside the home. The folder must
# stay in the home once links are followed, and can't be the home itself, a hidden folder, mail, tmp or logs.
resolve_root() { # user domain choice
  local u=$1 d=$2 c=$3 home hr p r rel
  home="/home/$u"
  [[ "$c" =~ ^[A-Za-z0-9._/~-]{1,200}$ ]] || return 1
  [[ "$c" == *..* ]] && return 1
  case "$c" in
    "~/"*) p="$home/${c#"~/"}" ;;
    "$home/"*) p="$c" ;;
    /*|*~*|-*) return 1 ;;
    *) p="$home/sites/$d/$c" ;;
  esac
  hr=$(realpath -m -- "$home" 2>/dev/null) || return 1
  r=$(realpath -m -- "$p" 2>/dev/null) || return 1
  # Links are followed, so check the real folder again (its name goes into the nginx config).
  [[ "$r" =~ ^/[A-Za-z0-9._/-]{1,300}$ ]] || return 1
  case "$r" in "$hr"/?*) ;; *) return 1 ;; esac
  rel="${r#"$hr"/}"
  case "/$rel" in */.*) return 1 ;; esac
  case "$rel" in mail|mail/*|tmp|tmp/*|logs|logs/*) return 1 ;; esac
  # nginx gets the path as written (under /home/<user>, like PHP's open_basedir), cleaned of // and /.
  realpath -ms -- "$p"
}
default_root() { echo "/home/$1/sites/$2/public"; }  # user domain
# The folder a site serves: the account's choice while it is still valid, else the default.
site_root() { # user domain
  local c r
  if [ -s "$DOCROOT/$2" ]; then
    c=$(head -1 "$DOCROOT/$2" | head -c 200)
    if r=$(resolve_root "$1" "$2" "$c"); then echo "$r"; return 0; fi
  fi
  default_root "$1" "$2"
}
# What the account sees: "public", "public/dist", "~/apps/shop/public".
root_label() { # user domain
  local c; c=$(head -1 "$DOCROOT/$2" 2>/dev/null | head -c 200 || true)
  if [ -n "$c" ] && resolve_root "$1" "$2" "$c" >/dev/null; then
    case "$c" in "/home/$1/"*) c="~/${c#"/home/$1/"}" ;; esac
    echo "${c%/}"
  else echo public; fi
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
  root=$(site_root "$user" "$d")
  install -d -m 755 "$ROOTS"; echo "$root" > "$ROOTS/$d"
  conf="$SITES/$d.conf"
  # Single-page apps (React, Vue...): an unknown path gets /index.html, so deep links work. Otherwise
  # PHP sites send it to index.php (@lp_front), the front controller of WordPress, Laravel...
  local front='location / { try_files $uri $uri/ @lp_front; }'
  [ -e "$SPA/$d" ] && front='location / { try_files $uri $uri/ /index.html =404; }'

  local php; php=$(php_snip "$user" "$d")
  write_extra "$d" 2>/dev/null || true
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
  elif [ -e "$BWBLOCK/$user" ]; then
    # The account used up its package's bandwidth for the month: 509 until the next month or a higher limit.
    cat > "$conf.new" <<CONF
# Managed by litePanel (nginx addon): bandwidth limit reached (bandwidth.sh lifts it).
server {
    listen 80;
    listen [::]:80;
    server_name $names;
    location ^~ /.well-known/acme-challenge/ { root $ACME; default_type text/plain; try_files \$uri =404; }
    include $SNIP/ssl/$d[.]conf;
    location / {
        default_type text/html;
        add_header Cache-Control "no-store" always;
        return 509 '<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Bandwidth limit reached</title><body style="font:16px system-ui,sans-serif;text-align:center;padding:15vh 16px"><h1>Bandwidth limit reached</h1><p>This website has used all the traffic its hosting plan allows this month. It is back next month, or sooner if the plan is upgraded.</p></body>';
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
    include $SNIP/extra/$d[.]conf;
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
    # A link is only followed when it and what it points to have the same owner, so a site
    # cannot publish another account's files.
    disable_symlinks if_not_owner;
    index index.php index.html index.htm;
    access_log /var/log/nginx/litepanel/$d.access.log;
    error_log /var/log/nginx/litepanel/$d.error.log warn;

    location ^~ /.well-known/acme-challenge/ { root $ACME; default_type text/plain; try_files \$uri =404; }
    include $SNIP/ssl/$d[.]conf;
    include $SNIP/extra/$d[.]conf;
    include $SNIP/php/$php[.]conf;
    location ~ \.php$ { return 403; }
    location ~ /\.(?!well-known) { deny all; }
    $front
    location @lp_front {
        include $SNIP/php/$php-front[.]conf;
        return 404;
    }
}
CONF
  fi
  mv -f "$conf.new" "$conf"
}

# Forgets a site's document root and single-page setting (the domain is gone).
forget_root() { rm -f -- "${DOCROOT:?}/${1:?}" "${SPA:?}/${1:?}" "${ROOTS:?}/${1:?}"; }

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

# ---- redirects, password-protected folders and error pages (per site, in $SNIP/extra/<domain>.conf)
RD="$LP_DATA_DIR/redirects"   # id|user|domain|path|target|code
PR="$LP_DATA_DIR/protected"   # id|user|domain|path|login
EP="$LP_DATA_DIR/errorpages"  # id|user|domain|code|page
HTP=/etc/nginx/litepanel/htpasswd
extras_init() { install -d -m 700 "$LP_DATA_DIR"; touch "$RD" "$PR" "$EP"; chmod 600 "$RD" "$PR" "$EP"; install -d -m 750 -o root -g "$(web_user)" "$HTP"; install -d -m 755 "$SNIP/extra"; }
valid_path() { [[ "$1" =~ ^/[A-Za-z0-9._~/-]{0,200}$ ]] && [[ "$1" != *..* ]]; }
valid_target() { [[ "$1" =~ ^https?://[A-Za-z0-9.-]+(:[0-9]+)?(/[^[:space:]\"\'{};\\]*)?$ ]]; }
new_id() { head -c 6 /dev/urandom | od -An -tx1 | tr -d ' \n'; }
owns_site() { [ -f "$REG/$2" ] && [ "$(cut -d' ' -f1 "$REG/$2")" = "$1" ]; }  # user domain

write_extra() { # domain
  local d=$1 f="$SNIP/extra/$1.conf" user id u dom path target code login page
  extras_init
  [ -f "$REG/$d" ] || { rm -f "$f"; return 0; }
  read -r user _ < "$REG/$d"
  {
    echo "# Managed by litePanel (nginx addon): redirects, protected folders, error pages."
    # The PHP addon's per-website post_max_size also sets the upload limit of the site.
    local pm; pm=$(sed -n 's/^post_max_size=\([0-9]*\)M$/\1/p' "/var/lib/litepanel-addons/data/php/site/$d" 2>/dev/null | head -1 || true)
    [ -z "$pm" ] || echo "client_max_body_size ${pm}m;"
    while IFS='|' read -r id u dom code page; do
      [ "$dom" = "$d" ] || continue
      echo "error_page $code $page;"
    done < "$EP"
    while IFS='|' read -r id u dom path login; do
      [ "$dom" = "$d" ] || continue
      echo "location ^~ ${path%/}/ {"
      echo "    auth_basic \"Private area\";"
      echo "    auth_basic_user_file $HTP/$id;"
      echo "    include $SNIP/php/$(php_snip "$user" "$d")[.]conf;"
      echo "    try_files \$uri \$uri/ =404;"
      echo "}"
    done < "$PR"
    while IFS='|' read -r id u dom path target code; do
      [ "$dom" = "$d" ] || continue
      if [ "$path" = "*" ]; then
        # The whole site moves (certificate checks still answer here).
        echo "if (\$request_uri !~ \"^/\\.well-known/\") { return $code ${target%/}\$request_uri; }"
      else
        echo "location = $path { return $code $target; }"
      fi
    done < "$RD"
  } > "$f.new"
  mv -f "$f.new" "$f"
}

# ---- bandwidth limit: a timer runs bandwidth.sh check (see bandwidth.sh) ----
setup_bandwidth() {
  local on="${LP_SETTING_BANDWIDTH_BLOCK:-1}"
  install -d -m 700 "$LP_DATA_DIR/bandwidth" "$BWBLOCK"
  case "$on" in 0|false|off) : > "$LP_DATA_DIR/bandwidth/off" ;; *) rm -f "$LP_DATA_DIR/bandwidth/off" ;; esac
  # Accounts the admin lets through (user names separated by spaces or commas).
  printf '%s\n' "${LP_SETTING_BANDWIDTH_ALLOW:-}" | tr -cs 'a-z0-9' '\n' | sed '/^$/d' > "$LP_DATA_DIR/bandwidth/allow"
  command -v sqlite3 >/dev/null || { if [ "${LP_FAMILY:-debian}" = rhel ]; then dnf install -y -q sqlite >/dev/null 2>&1; else apt-get install -y -qq sqlite3 >/dev/null 2>&1; fi; } || true
  cat > /etc/systemd/system/litepanel-nginx-bandwidth.service <<UNIT
# Managed by litePanel (nginx addon).
[Unit]
Description=litePanel: block accounts over their bandwidth limit
[Service]
Type=oneshot
Environment=LP_ADDON_DIR=/var/lib/litepanel-addons/installed/nginx LP_DATA_DIR=/var/lib/litepanel-addons/data/nginx LP_FAMILY=${LP_FAMILY:-debian}
ExecStart=/bin/bash /var/lib/litepanel-addons/installed/nginx/bandwidth.sh check
UNIT
  cat > /etc/systemd/system/litepanel-nginx-bandwidth.timer <<UNIT
# Managed by litePanel (nginx addon).
[Unit]
Description=litePanel: bandwidth limit check
[Timer]
OnBootSec=3min
OnUnitActiveSec=10min
[Install]
WantedBy=timers.target
UNIT
  systemctl daemon-reload
  systemctl enable --now litepanel-nginx-bandwidth.timer >/dev/null 2>&1 || true
}
