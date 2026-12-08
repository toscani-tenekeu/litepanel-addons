# Shared by the Apache addon scripts.
set -euo pipefail
cd /

NGINX_DATA=/var/lib/litepanel-addons/data/nginx
NGINX_DIR=/var/lib/litepanel-addons/installed/nginx
SNIPAPP=/etc/nginx/litepanel/app            # <domain>.conf: nginx sends the site to an engine
PHPSNIP=/etc/nginx/litepanel/php
DOMAINS="$LP_DATA_DIR/domains"              # lines: domain user
MARK="# Managed by litePanel (Apache addon)."

if [ "${LP_FAMILY:-debian}" = rhel ]; then
  PKG=httpd; SVC=httpd; CONF=/etc/httpd/litepanel; MAIN=/etc/httpd/conf.d/litepanel.conf
  LOGD=/var/log/httpd; SOCKDIR=/run/php-fpm; WEBUSER=nginx
else
  PKG=apache2; SVC=apache2; CONF=/etc/apache2/litepanel; MAIN=/etc/apache2/conf-available/litepanel.conf
  LOGD=/var/log/apache2; SOCKDIR=/run/php; WEBUSER=www-data
fi
SITES="$CONF/sites"

port() { local p="${LP_SETTING_PORT:-8089}"; case "$p" in ''|*[!0-9]*) p=8089 ;; esac; [ "$p" -ge 1024 ] && [ "$p" -le 65535 ] || p=8089; echo "$p"; }
# The port Apache really listens on (kept from install so that a changed setting cannot strand sites).
active_port() { local f="$LP_DATA_DIR/port"; if [ -s "$f" ]; then head -c 6 "$f"; else port; fi; }

apachectl_bin() { if command -v apache2ctl >/dev/null 2>&1; then echo apache2ctl; else echo apachectl; fi; }
apache_test() { local out; if ! out=$($(apachectl_bin) -t 2>&1); then echo "$out" >&2; return 1; fi; }
apache_reload() { apache_test || return 1; systemctl reload "$SVC" 2>/dev/null || systemctl restart "$SVC"; }

# Who answers for a domain in nginx right now: "" (nginx itself), "apache", or another engine's marker line.
snippet_owner() { # domain
  local f="$SNIPAPP/$1.conf"
  [ -f "$f" ] || { echo ""; return 0; }
  if [ "$(head -1 "$f")" = "$MARK" ]; then echo apache; else head -1 "$f" | head -c 100; fi
}

# Asks the nginx addon to redraw one site (it serves the snippet when $SNIPAPP/<domain>.conf exists).
nginx_render() {
  ( export LP_ADDON_DIR="$NGINX_DIR" LP_DATA_DIR="$NGINX_DATA"
    . "$NGINX_DIR/lib.sh"
    render "$1"
    apply )
}

# The PHP-FPM pool socket of the site: the account's own, or the PHP addon's choice for this domain.
fpm_socket() { # user domain
  local f="$PHPSNIP/by-domain/$2" v name="$1" dir=$SOCKDIR
  if [ -s "$f" ]; then
    v=$(head -c 40 "$f")
    if [[ "$v" =~ ^$1-[0-9]\.[0-9]+$ ]]; then
      name=$v
      # AlmaLinux/Rocky: another version is one of Remi's collections, with its own run folder.
      v=${v##*-}
      [ "$LP_FAMILY" = rhel ] && dir="/var/opt/remi/php${v//./}/run/php-fpm"
    fi
  fi
  echo "$dir/lp-$name.sock"
}

# Names a domain answers to, as nginx draws them: the domain, its aliases and www.<name>.
site_names() { # domain
  local d=$1 names a n
  names="$d"
  if [ -d "$NGINX_DATA/aliases/$d" ]; then
    for a in "$NGINX_DATA/aliases/$d"/*; do [ -e "$a" ] && names="$names $(basename "$a")"; done
  fi
  for n in $names; do
    case "$n" in www.*) continue ;; esac
    case " $names " in *" www.$n "*) continue ;; esac
    [ -f "$NGINX_DATA/sites/www.$n" ] || names="$names www.$n"
  done
  echo "$names"
}

# The folder the website serves, as the nginx addon drew it (its Websites page can move it, for
# example to public/public for Laravel); the default when nginx has not drawn it.
site_root() { # user domain
  local r; r=$(head -1 "$NGINX_DATA/roots/$2" 2>/dev/null | head -c 300 || true)
  if [[ "$r" =~ ^/[A-Za-z0-9._/-]+$ ]] && [[ "$r" == "/home/$1/"* ]] && [[ "$r" != *..* ]]; then echo "$r"; else echo "/home/$1/sites/$2/public"; fi
}

# What .htaccess files may set besides AuthConfig, Indexes (with mod_expires) and Limit.
HTACCESS_LIST="RewriteEngine RewriteBase RewriteCond RewriteRule RewriteOptions Redirect RedirectMatch RedirectPermanent RedirectTemp ErrorDocument Header RequestHeader SetEnvIf SetEnvIfNoCase SetEnvIfExpr BrowserMatch BrowserMatchNoCase SetEnv UnsetEnv AddType AddCharset AddEncoding AddLanguage AddDefaultCharset DefaultLanguage AddOutputFilterByType FileETag"

write_vhost() { # domain user
  local d=$1 u=$2 names root sock p
  names=$(site_names "$d"); root=$(site_root "$u" "$d"); sock=$(fpm_socket "$u" "$d"); p=$(active_port)
  install -d -m 755 "$SITES"
  cat > "$SITES/$d.conf.new" <<VH
$MARK Changes here are overwritten.
<VirtualHost 127.0.0.1:$p>
    ServerName $d
    ServerAlias ${names#"$d"}
    DocumentRoot $root
    DirectoryIndex index.php index.html index.htm
    ErrorLog $LOGD/lp-$d.error.log
    CustomLog $LOGD/lp-$d.access.log litepanel
    <Directory $root>
        # A link is only followed when it and what it points to have the same owner.
        Options -Indexes -FollowSymLinks +SymLinksIfOwnerMatch
        # .htaccess files get the directives websites use (rewrites, redirects, headers, access
        # rules, caching); anything else in them (Options, SetHandler, php_value...) is skipped with
        # a line in the error log instead of breaking the whole website.
        AllowOverride AuthConfig Indexes Limit Nonfatal=All
        AllowOverrideList $HTACCESS_LIST
        Require all granted
    </Directory>
    <FilesMatch "\.php\$">
        SetHandler "proxy:unix:$sock|fcgi://localhost"
    </FilesMatch>
    # PHP only ever runs in this account's own pool, with the pool's own settings.
    ProxyFCGISetEnvIf "%{HANDLER} != 'proxy:unix:$sock|fcgi://localhost'" SCRIPT_FILENAME "/nonexistent"
    ProxyFCGISetEnvIf "true" !PHP_VALUE
    ProxyFCGISetEnvIf "true" !PHP_ADMIN_VALUE
</VirtualHost>
VH
  mv -f "$SITES/$d.conf.new" "$SITES/$d.conf"
}

registered() { [ -f "$DOMAINS" ] && awk -v d="$1" '$1 == d {f=1} END {exit !f}' "$DOMAINS"; }
forget() { [ -f "$DOMAINS" ] || return 0; awk -v d="$1" '$1 != d' "$DOMAINS" > "$DOMAINS.new" && mv -f "$DOMAINS.new" "$DOMAINS"; }
drop_files() { # domain: removes its snippet (only ours) and vhost
  local d=${1:?}
  if [ "$(snippet_owner "$d")" = apache ]; then rm -f -- "${SNIPAPP:?}/${d:?}.conf"; fi
  rm -f -- "${SITES:?}/${d:?}.conf"
}

# Draws every website on Apache again (after an upgrade of the addon, or a new port).
redraw_all() {
  local d u
  [ -f "$DOMAINS" ] || return 0
  while read -r d u; do
    [ -n "$d" ] && [ -n "$u" ] || continue
    if id "$u" >/dev/null 2>&1 && [ -f "$NGINX_DATA/sites/$d" ]; then write_vhost "$d" "$u"; fi
  done < "$DOMAINS"
}

# Puts a domain back on nginx (the vhost goes, nginx draws the site again).
release() { # domain
  local d=${1:?} was=""
  [ "$(snippet_owner "$d")" = apache ] && was=1
  drop_files "$d"
  forget "$d"
  [ -z "$was" ] || nginx_render "$d" || true
}

write_proxy() { # domain
  install -d -m 755 "$SNIPAPP"
  cat > "$SNIPAPP/$1.conf.new" <<CONF
$MARK
proxy_pass http://127.0.0.1:$(active_port);
proxy_http_version 1.1;
proxy_set_header Host \$host;
proxy_set_header X-Real-IP \$remote_addr;
proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
proxy_set_header X-Forwarded-Proto \$scheme;
proxy_set_header Upgrade \$http_upgrade;
proxy_set_header Connection "upgrade";
proxy_read_timeout 300s;
CONF
  mv -f "$SNIPAPP/$1.conf.new" "$SNIPAPP/$1.conf"
}

write_global() {
  local p; p=$(active_port)
  install -d -m 755 "$CONF" "$SITES"
  cat > "$CONF/global.conf" <<G
$MARK
ServerName localhost
ServerTokens Prod
ServerSignature Off
TraceEnable Off
Timeout 300
User $WEBUSER
Group $WEBUSER

# nginx is in front: take the visitor's address from X-Forwarded-For (only from this machine).
RemoteIPHeader X-Forwarded-For
RemoteIPInternalProxy 127.0.0.1 ::1
LogFormat "%a %l %u %t \"%r\" %>s %b \"%{Referer}i\" \"%{User-Agent}i\"" litepanel

# nginx ended the HTTPS connection: tell the apps.
SetEnvIf X-Forwarded-Proto "^https\$" HTTPS=on

<Directory />
    Options SymLinksIfOwnerMatch
    AllowOverride None
    Require all denied
</Directory>
# Account homes: a link is followed only when it and what it points to have the same owner, so a
# website can never show another account's files (nor be a link to another account's folder).
<Directory /home>
    Options SymLinksIfOwnerMatch
    AllowOverride None
</Directory>
<DirectoryMatch "/\.(git|svn|hg)">
    Require all denied
</DirectoryMatch>
<FilesMatch "^\.(?!well-known)">
    Require all denied
</FilesMatch>

# Any name that is not one of the sites below gets nothing.
<VirtualHost 127.0.0.1:$p>
    ServerName default.invalid
    <Location "/">
        Require all denied
    </Location>
</VirtualHost>
IncludeOptional $SITES/*.conf
G
  if [ "$LP_FAMILY" = rhel ]; then
    printf '# Managed by litePanel (Apache addon).\nListen 127.0.0.1:%s\nInclude %s/global.conf\n' "$p" "$CONF" > "$MAIN"
  else
    printf '# Managed by litePanel (Apache addon): Apache listens on this machine only; nginx keeps 80 and 443.\nListen 127.0.0.1:%s\n' "$p" > /etc/apache2/ports.conf
    echo "Include $CONF/global.conf" > "$MAIN"
  fi
}
