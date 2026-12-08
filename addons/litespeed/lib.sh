# Shared by the LiteSpeed addon scripts.
set -euo pipefail
cd /
LS=/usr/local/lsws
CONF="$LS/conf/httpd_config.conf"
REG="$LP_DATA_DIR/sites"                       # sites/<domain> holds the account's name
SNIPAPP=/etc/nginx/litepanel/app               # nginx: this snippet makes a site be served by a backend
NGINX_DIR=/var/lib/litepanel-addons/installed/nginx
NGINX_DATA=/var/lib/litepanel-addons/data/nginx
PHP_DATA=/var/lib/litepanel-addons/data/php
MARK="# Managed by litePanel (LiteSpeed addon)."
PINS="$LP_ADDON_DIR/pins.py"                   # holds a website folder's path in place while OpenLiteSpeed serves it

# Settings arrive as LP_SETTING_* when the panel runs a script. They are kept in a file so that
# runs from other addons (the PHP addon after a version change) use the same values.
SETTINGS_FILE="$LP_DATA_DIR/settings.env"
keep_settings() {
  if [ -n "${LP_SETTING_PORT:-}" ]; then
    ( umask 077; env | grep '^LP_SETTING_' | sed 's/^/export /; s/=\(.*\)$/=\x27\1\x27/' > "$SETTINGS_FILE" ) || true
  elif [ -f "$SETTINGS_FILE" ]; then
    . "$SETTINGS_FILE"
  fi
}
keep_settings

port() { local p="${LP_SETTING_PORT:-8088}"; case "$p" in ''|*[!0-9]*) p=8088 ;; esac; echo "$p"; }
num() { case "${1:-}" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }
offered() { local v="${LP_SETTING_PHP_VERSIONS:-8.3 8.4 8.2 8.1 8.5}"; echo "$v" | tr -cs '0-9.' ' '; }
default_php() { set -- $(offered); echo "${1:-8.3}"; }
web_user() { if [ "$LP_FAMILY" = rhel ]; then echo nginx; else echo www-data; fi; }
nodots() { echo "${1//./}"; }
lsphp_bin() { echo "$LS/lsphp$(nodots "$1")/bin/lsphp"; }

# ---- the OpenLiteSpeed packages
add_repo() {
  . /etc/os-release
  if [ "$LP_FAMILY" = rhel ]; then
    local major="${VERSION_ID%%.*}" arch; arch=$(uname -m)
    dnf install -y -q epel-release >/dev/null 2>&1 || true
    # lsphp's gd extension links to gd3php, which comes from Remi's safe repository.
    rpm -q remi-release >/dev/null 2>&1 || dnf install -y -q "https://rpms.remirepo.net/enterprise/remi-release-$major.rpm" >/dev/null 2>&1 || true
    # EL 10 refuses SHA-1 keys: its packages are signed with LiteSpeed's 2025 key.
    local key=RPM-GPG-KEY-litespeed; [ "$major" -ge 10 ] && key=RPM-GPG-KEY-litespeed2025
    cat > /etc/yum.repos.d/litespeed.repo <<REPO
$MARK
[litespeed]
name=LiteSpeed Technologies
baseurl=https://rpms.litespeedtech.com/centos/$major/$arch/
enabled=1
gpgcheck=1
gpgkey=https://rpms.litespeedtech.com/centos/$key
[litespeed-update]
name=LiteSpeed Technologies updates
baseurl=https://rpms.litespeedtech.com/centos/$major/update/$arch/
enabled=1
gpgcheck=1
gpgkey=https://rpms.litespeedtech.com/centos/$key
REPO
  else
    command -v gpg >/dev/null || DEBIAN_FRONTEND=noninteractive apt-get install -y -qq gnupg >/dev/null
    install -d -m 755 /usr/share/keyrings
    curl -fsSL --max-time 60 https://rpms.litespeedtech.com/debian/lst_repo.gpg | gpg --dearmor > /usr/share/keyrings/litespeed.gpg.new
    mv -f /usr/share/keyrings/litespeed.gpg.new /usr/share/keyrings/litespeed.gpg
    echo "deb [signed-by=/usr/share/keyrings/litespeed.gpg] https://rpms.litespeedtech.com/debian/ ${VERSION_CODENAME} main" > /etc/apt/sources.list.d/litespeed.list
    apt-get update -qq >/dev/null 2>&1 || true
  fi
}

pkg_install() { # packages...
  if [ "$LP_FAMILY" = rhel ]; then dnf install -y -q "$@" >/dev/null
  else DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 apt-get install -y -qq "$@" >/dev/null; fi
}

# One lsphp version (the PHP of LSAPI), with the extensions sites usually need.
ensure_lsphp() { # 8.3
  local v=$1 n; n=$(nodots "$1")
  [[ "$v" =~ ^[0-9]\.[0-9]{1,2}$ ]] || return 1
  [ -x "$(lsphp_bin "$v")" ] && return 0
  if [ "$LP_FAMILY" = rhel ]; then
    pkg_install "lsphp$n" "lsphp$n-common" || return 1
    local e; for e in mysqlnd mbstring gd xml curl intl opcache zip; do pkg_install "lsphp$n-$e" 2>/dev/null || true; done
  else
    pkg_install "lsphp$n" "lsphp$n-common" "lsphp$n-mysql" "lsphp$n-curl" "lsphp$n-intl" "lsphp$n-opcache" "lsphp$n-sqlite3" || return 1
  fi
  [ -x "$(lsphp_bin "$v")" ]
}

# ---- which PHP a site uses: the PHP addon's choice for the domain, else the server's own, else the default
php_for() { # domain user
  local d=$1 u=$2 v="" f="/etc/nginx/litepanel/php/by-domain/$1"
  if [ -s "$f" ]; then v=$(head -c 40 "$f"); if [[ "$v" =~ ^$u-([0-9]\.[0-9]+)$ ]]; then v="${BASH_REMATCH[1]}"; else v=""; fi; fi
  if [ -z "$v" ] && [ -s "$PHP_DATA/system-version" ]; then v=$(head -c 10 "$PHP_DATA/system-version"); fi
  [[ "$v" =~ ^[0-9]\.[0-9]+$ ]] || v=""
  case " $(offered) " in *" $v "*) ;; *) v=$(default_php) ;; esac
  echo "$v"
}

# Every name the site answers for (the same as the nginx addon).
names_of() { # domain
  local d=$1 names a n
  names="$d"
  if [ -d "$NGINX_DATA/aliases/$d" ]; then
    for a in "$NGINX_DATA/aliases/$d"/*; do if [ -e "$a" ]; then names="$names $(basename "$a")"; fi; done
  fi
  for n in $names; do
    case "$n" in www.*) continue ;; esac
    case " $names " in *" www.$n "*) continue ;; esac
    [ -f "$NGINX_DATA/sites/www.$n" ] || names="$names www.$n"
  done
  echo "$names"
}

domains() { local f; for f in "$REG"/*; do if [ -f "$f" ]; then basename "$f"; fi; done; return 0; }
owner_of() { head -c 64 "$REG/$1"; }

# ---- the OpenLiteSpeed configuration
write_main() { # (reads the registry)
  local d u names maps="" vh="" wu; wu=$(web_user)
  for d in $(domains); do
    u=$(owner_of "$d"); id "$u" >/dev/null 2>&1 || continue
    site_safe "$u" "$d" || continue
    names=$(names_of "$d"); names=${names// /, }
    # Links are followed only when they and their target have the same owner (OpenLiteSpeed also
    # refuses a website folder that is such a link when it loads), and only files of the account
    # (or root's, outside the folders denied below) are served, even if the folder is swapped later.
    vh="$vh
virtualHost lp-$d {
  vhRoot                  /home/$u/sites/$d/
  configFile              \$SERVER_ROOT/conf/vhosts/lp-$d/vhconf.conf
  allowSymbolLink         2
  forceStrictOwnership    1
  enableScript            1
  restrained              1
  setUIDMode              2
  user                    $u
  group                   $u
}
"
    maps="$maps  map                     lp-$d $names
"
  done
  cat > "$CONF.new" <<EOF
$MARK Changes here are overwritten.
serverName                localhost
user                      $wu
group                     $wu
priority                  0
autoRestart               1
chrootPath                /
enableChroot              0
inMemBufSize              60M
swappingDir               /tmp/lshttpd/swap
autoFix503                1
gracefulRestartTimeout    60
mime                      conf/mime.properties
showVersionNumber         0
useIpInProxyHeader        1
indexFiles                index.php, index.html, index.htm
disableWebAdmin           0

errorlog logs/error.log {
  logLevel                WARN
  debugLevel              0
  rollingSize             10M
  enableStderrLog         1
}

accessLog logs/access.log {
  rollingSize             10M
  keepDays                7
  compressArchive         0
}

tuning {
  maxConnections          10000
  maxSSLConnections       10000
  connTimeout             300
  maxKeepAliveReq         10000
  smartKeepAlive          0
  keepAliveTimeout        5
  eventDispatcher         best
  maxCachedFileSize       4096
  totalInMemCacheSize     20M
  maxMMapFileSize         256K
  totalMMapCacheSize      40M
  useSendfile             1
  fileETag                28
  maxReqURLLen            32768
  maxReqHeaderSize        65536
  maxReqBodySize          2047M
  maxDynRespHeaderSize    32768
  maxDynRespSize          2047M
  enableGzipCompress      1
  enableDynGzipCompress   1
  gzipCompressLevel       6
  compressibleTypes       default
  quicEnable              0
}

# Checked against the real path of every file served (checkSymbolLink 1).
accessDenyDir {
  dir                     /
  dir                     /etc/*
  dir                     /dev/*
  dir                     /proc/*
  dir                     /sys/*
  dir                     /root/*
  dir                     /run/*
  dir                     /var/*
  dir                     /tmp/*
  dir                     /boot/*
  dir                     conf/*
  dir                     admin/conf/*
}

fileAccessControl {
  followSymbolLink        2
  checkSymbolLink         1
  requiredPermissionMask  000
  restrictedPermissionMask 000
}

CGIRLimit {
  maxCGIInstances         20
  minUID                  11
  minGID                  10
  priority                0
  CPUSoftLimit            10
  CPUHardLimit            50
  memSoftLimit            2047M
  memHardLimit            2047M
  procSoftLimit           400
  procHardLimit           450
}

accessControl {
  allow                   127.0.0.1T, ::1T
}
$vh
listener litepanel {
  address                 127.0.0.1:$(port)
  secure                  0
$maps}

module cache {
  ls_enabled              1
  checkPrivateCache       1
  checkPublicCache        1
  maxCacheObjSize         10000000
  maxStaleAge             200
  qsCache                 1
  reqCookieCache          1
  respCookieCache         1
  ignoreReqCacheCtrl      1
  ignoreRespCacheCtrl     0
  enableCache             0
  expireInSeconds         3600
  enablePrivateCache      0
  privateExpireInSeconds  3600
}
EOF
  mv -f "$CONF.new" "$CONF"
}

# The folder the website serves, relative to its site folder (the vhost root): the one the nginx addon
# drew (its Websites page can move it, for example to public/public for Laravel) when it is inside the
# site folder, else public.
doc_root() { # user domain
  local r base="/home/$1/sites/$2/"; r=$(head -1 "$NGINX_DATA/roots/$2" 2>/dev/null | head -c 300 || true)
  if [[ "$r" =~ ^/[A-Za-z0-9._/-]+$ ]] && [[ "$r" == "$base"?* ]] && [[ "$r" != *..* ]]; then echo "${r#"$base"}"; else echo public; fi
}

# Folders in the home are made by the account itself, never by root (it may have put a link in their place).
home_dir() { # user mode path
  runuser -u "$1" -- sh -c 'cd / && mkdir -p -- "$2" && chmod "$1" -- "$2"' sh "$2" "$3" ||
    echo "Could not prepare $3. Check what is there." >&2
}

write_vhost() { # domain
  local d=$1 u v mem up kids disable="" dir dr
  u=$(owner_of "$d"); v=$(php_for "$d" "$u"); dr=$(doc_root "$u" "$d")
  mem=$(num "${LP_SETTING_MEMORY_LIMIT_MB:-}" 256); up=$(num "${LP_SETTING_UPLOAD_MB:-}" 64); kids=$(num "${LP_SETTING_MAX_CHILDREN:-}" 5)
  [ "${LP_SETTING_BLOCK_SHELL:-1}" = 1 ] && disable="exec,passthru,shell_exec,system,proc_open,popen,pcntl_exec"
  dir="$LS/conf/vhosts/lp-$d"
  install -d -m 755 "$dir"
  home_dir "$u" 700 "/home/$u/tmp"
  cat > "$dir/vhconf.conf" <<EOF
$MARK
docRoot                   \$VH_ROOT/$dr/
enableGzip                1

index {
  useServer               0
  indexFiles              index.php, index.html, index.htm
  autoIndex               0
}

context / {
  allowBrowse             1
  location                \$DOC_ROOT/
  rewrite {
    RewriteFile           .htaccess
  }
}

rewrite {
  enable                  1
  autoLoadHtaccess        1
  rules                   <<<END_rules
# The visitor came in over HTTPS at nginx.
RewriteCond %{HTTP:X-Forwarded-Proto} =https
RewriteRule .* - [E=HTTPS:on]
# Hidden files stay private (certificate checks are answered by nginx).
RewriteRule (^|/)\.(?!well-known/) - [F,L]
END_rules
}

extprocessor lsphp-$d {
  type                    lsapi
  address                 uds://tmp/lshttpd/lp-$d.sock
  maxConns                $kids
  env                     PHP_LSAPI_CHILDREN=$kids
  env                     LSAPI_AVOID_FORK=200M
  initTimeout             60
  retryTimeout            0
  persistConn             1
  respBuffer              0
  autoStart               1
  path                    $(lsphp_bin "$v")
  backlog                 100
  instances               1
  extUser                 $u
  extGroup                $u
  priority                0
  memSoftLimit            0
  memHardLimit            0
  procSoftLimit           400
  procHardLimit           500
}

scriptHandler {
  add                     lsapi:lsphp-$d php
}

phpIniOverride {
  php_admin_value open_basedir /home/$u/:/tmp/:/usr/share/php/:/dev/urandom
  php_admin_value upload_tmp_dir /home/$u/tmp
  php_admin_value session.save_path /home/$u/tmp
  php_admin_value sys_temp_dir /home/$u/tmp
  php_admin_value memory_limit ${mem}M
  php_admin_value upload_max_filesize ${up}M
  php_admin_value post_max_size ${up}M
  php_admin_value disable_functions $disable
  php_admin_flag expose_php off
}
EOF
}

# Every folder pins.py holds for a website: /home/<user>/sites, sites/<domain>, and each folder
# down to the one it serves (doc_root() can return "public" or "public/public").
site_pin_paths() { # user domain doc_root
  local u=$1 d=$2 dr=$3 acc="/home/$u/sites" part
  echo "$acc"
  acc="$acc/$d"; echo "$acc"
  if [ "$dr" != . ] && [ -n "$dr" ]; then
    local IFS=/
    for part in $dr; do acc="$acc/$part"; echo "$acc"; done
  fi
}

# Holds every folder on the website's path in place (bind mounts via pins.py, opened without
# following links), so it cannot be swapped for another account's folder while OpenLiteSpeed
# trusts the owner it read at load time. A link anywhere on that path is refused, not followed.
pin_site() { # user domain
  local u=$1 d=$2 dr rel
  dr=$(doc_root "$u" "$d")
  rel="sites/$d"
  [ "$dr" = . ] || [ -z "$dr" ] || rel="$rel/$dr"
  "$PINS" pin "$u" "$rel"
}

# The website folder must be a real folder of the account, with no link on its path: pin_site()
# both checks this (as root, opening each folder without following links) and holds it in place.
site_safe() { # user domain
  local u=$1 d=$2 out
  if ! out=$(pin_site "$u" "$d" 2>&1); then
    echo "The website folder of $d could not be held safely for LiteSpeed ($out); $d is left out of LiteSpeed until it is fixed." >&2
    return 1
  fi
  return 0
}

# Lets go of every hold this addon made that no website kept on LiteSpeed still needs
# (the panel runs this only after OpenLiteSpeed has restarted with the new configuration).
release_pins() {
  local d u dr
  local -a want=()
  for d in $(domains); do
    u=$(owner_of "$d"); id "$u" >/dev/null 2>&1 || continue
    [ -f "$NGINX_DATA/sites/$d" ] || continue
    dr=$(doc_root "$u" "$d")
    while IFS= read -r p; do want+=("$p"); done < <(site_pin_paths "$u" "$d" "$dr")
  done
  "$PINS" keep "${want[@]}"
}

# Lets go of the holds of one website only, keeping every other hold: used by the nginx addon
# right before it deletes a site's files, so the removal is not refused.
release_domain_pins() { # user domain
  local u=$1 d=$2 dr p x skip
  dr=$(doc_root "$u" "$d")
  local -a drop=()
  while IFS= read -r p; do drop+=("$p"); done < <(site_pin_paths "$u" "$d" "$dr")
  local -a keep_list=()
  while IFS= read -r p; do
    skip=0
    for x in "${drop[@]}"; do [ "$p" = "$x" ] && { skip=1; break; }; done
    [ $skip = 1 ] || keep_list+=("$p")
  done < <("$PINS" list)
  "$PINS" keep "${keep_list[@]}"
}

# Re-makes every hold before OpenLiteSpeed starts (systemd ExecStartPre): mounts never survive
# a reboot on their own.
pin_all() {
  local d u
  for d in $(domains); do
    u=$(owner_of "$d"); id "$u" >/dev/null 2>&1 || continue
    [ -f "$NGINX_DATA/sites/$d" ] || continue
    pin_site "$u" "$d" || echo "Could not re-hold the website folder of $d after boot; it is left out of LiteSpeed until it is fixed." >&2
  done
  return 0
}

# Writes the whole configuration from the registry and reloads OpenLiteSpeed.
# Puts the old one back (and fails) when the server does not come up with the new one.
rebuild() {
  local d u v keep prev f ok=0
  for d in $(domains); do
    u=$(owner_of "$d")
    if ! id "$u" >/dev/null 2>&1 || [ ! -f "$NGINX_DATA/sites/$d" ]; then continue; fi
    v=$(php_for "$d" "$u")
    ensure_lsphp "$v" || echo "PHP $v could not be installed for LiteSpeed; $d uses $(default_php)." >&2
  done
  prev=$(mktemp); cp -p "$CONF" "$prev" 2>/dev/null || : > "$prev"
  write_main
  keep=" "
  for d in $(domains); do
    id "$(owner_of "$d")" >/dev/null 2>&1 || continue
    write_vhost "$d"; keep="$keep$d "
  done
  for f in "$LS/conf/vhosts"/lp-*; do
    [ -d "$f" ] || continue
    d=$(basename "$f"); d=${d#lp-}
    case "$keep" in *" $d "*) ;; *) rm -rf -- "${f:?}" ;; esac
  done
  harden_admin
  systemctl enable lshttpd >/dev/null 2>&1 || true
  systemctl restart lshttpd >/dev/null 2>&1 || true
  for _ in 1 2 3 4 5 6 7 8; do
    if ss -ltnH "sport = :$(port)" 2>/dev/null | grep -q 127.0.0.1; then ok=1; break; fi
    sleep 1
  done
  if [ $ok = 0 ]; then
    cp -p "$prev" "$CONF"; rm -f -- "${prev:?}"
    systemctl restart lshttpd >/dev/null 2>&1 || true
    echo "OpenLiteSpeed did not start with the new configuration; the old one is back." >&2
    return 1
  fi
  rm -f -- "${prev:?}"
  release_pins || true
}

# WebAdmin (port 7080) only on this computer.
harden_admin() {
  local f="$LS/admin/conf/admin_config.conf"
  if [ -f "$f" ]; then sed -i 's/^\( *address  *\)\*:7080/\1127.0.0.1:7080/' "$f"; fi
  return 0
}

# ---- the nginx side: a snippet that sends the site to OpenLiteSpeed
nginx_render() { # domain
  ( export LP_ADDON_DIR="$NGINX_DIR" LP_DATA_DIR="$NGINX_DATA"
    . "$NGINX_DIR/lib.sh"
    render "$1"
    apply )
}
write_proxy() { # domain
  install -d -m 755 "$SNIPAPP"
  cat > "$SNIPAPP/$1.conf" <<CONF
$MARK
proxy_pass http://127.0.0.1:$(port);
proxy_http_version 1.1;
proxy_set_header Host \$host;
proxy_set_header X-Real-IP \$remote_addr;
proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
proxy_set_header X-Forwarded-Proto \$scheme;
proxy_set_header X-Forwarded-Host \$host;
proxy_set_header Connection "";
proxy_read_timeout 300s;
CONF
}
ours() { [ -f "$SNIPAPP/$1.conf" ] && grep -qF "$MARK" "$SNIPAPP/$1.conf"; }
# Back to nginx for a site (the registry entry and the snippet).
release() { # domain
  local d=${1:?}
  if ours "$d"; then rm -f -- "${SNIPAPP:?}/${d:?}.conf"; fi
  rm -f -- "${REG:?}/${d:?}"
  return 0
}
