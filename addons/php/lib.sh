# Shared by the PHP addon scripts.
set -euo pipefail

SNIP=/etc/nginx/litepanel/php

DOMV="${LP_DATA_DIR:-/var/lib/litepanel-addons/data/php}/domains"  # lines: domain user version
SYSV_FILE="${LP_DATA_DIR:-/var/lib/litepanel-addons/data/php}/system-version"

# The server's own PHP version (the one installed first), kept so that adding
# other versions, which can move the "php" command, never changes it.
system_version() {
  local v=""
  [ -s "$SYSV_FILE" ] && v=$(head -c 10 "$SYSV_FILE")
  if ! [[ "$v" =~ ^[0-9]\.[0-9]+$ ]]; then
    v=$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')
    install -d -m 700 "$(dirname "$SYSV_FILE")"; echo "$v" > "$SYSV_FILE"
  fi
  echo "$v"
}

detect() {
  if [ "$LP_FAMILY" = rhel ]; then
    POOLD=/etc/php-fpm.d; SVC=php-fpm; SOCKDIR=/run/php-fpm; WEBUSER=nginx; FPM=php-fpm
  else
    local v; v=$(system_version)
    POOLD=/etc/php/$v/fpm/pool.d; SVC=php$v-fpm; SOCKDIR=/run/php; WEBUSER=www-data; FPM=php-fpm$v
  fi
}

# ---- other PHP versions: Ondřej Surý's packages (Ubuntu, Debian) or Remi's phpXY collections (AlmaLinux, Rocky) ----
offered() { local v="${LP_SETTING_PHP_VERSIONS:-8.4 8.3 8.2 8.1}"; echo "$v" | tr -cs '0-9.' ' '; }
valid_v() { [[ "$1" =~ ^[0-9]\.[0-9]{1,2}$ ]]; }
nodot() { echo "${1//./}"; } # 8.3 -> 83 (Remi's names)
# Where one more version keeps its pools and sockets, and its service.
ver_poold() { if [ "$LP_FAMILY" = rhel ]; then echo "/etc/opt/remi/php$(nodot "$1")/php-fpm.d"; else echo "/etc/php/$1/fpm/pool.d"; fi; }
ver_sockdir() { if [ "$LP_FAMILY" = rhel ]; then echo "/var/opt/remi/php$(nodot "$1")/run/php-fpm"; else echo "/run/php"; fi; }
ver_svc() { if [ "$LP_FAMILY" = rhel ]; then echo "php$(nodot "$1")-php-fpm"; else echo "php$1-fpm"; fi; }
# The other versions installed (not the server's own).
extra_versions() {
  local sys; sys=$(system_version)
  if [ "$LP_FAMILY" = rhel ]; then
    ls /etc/opt/remi 2>/dev/null | sed -n 's/^php\([0-9]\)\([0-9]\{1,2\}\)$/\1.\2/p'
  else
    ls /etc/php 2>/dev/null
  fi | grep -vxF "$sys" || true
}

# Adds Ondřej Surý's PHP packages (the usual source for several PHP versions).
add_php_repo() {
  ls /etc/apt/sources.list.d/ 2>/dev/null | grep -qiE 'ondrej|sury' && return 0
  . /etc/os-release
  if [ "${ID:-}" = ubuntu ]; then
    DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 apt-get install -y -qq software-properties-common >/dev/null 2>&1
    add-apt-repository -y ppa:ondrej/php >/dev/null 2>&1
  else
    local deb; deb=$(mktemp --suffix=.deb)
    curl -fsSL --max-time 60 -o "$deb" https://packages.sury.org/debsuryorg-archive-keyring.deb
    dpkg -i "$deb" >/dev/null; rm -f -- "$deb"
    echo "deb [signed-by=/usr/share/keyrings/debsuryorg-archive-keyring.gpg] https://packages.sury.org/php/ ${VERSION_CODENAME} main" > /etc/apt/sources.list.d/php-sury.list
  fi
  apt-get update -qq >/dev/null 2>&1 || true
}

# AlmaLinux/Rocky: EPEL, CRB and Remi's repository (its phpXY collections install next to the system PHP
# and never replace it; the remi-modular streams stay off).
add_remi_repo() {
  rpm -q remi-release >/dev/null 2>&1 && return 0
  local m; m=$(. /etc/os-release; echo "${VERSION_ID%%.*}")
  rpm -q epel-release >/dev/null 2>&1 || dnf install -y -q epel-release >/dev/null 2>&1 \
    || dnf install -y -q "https://dl.fedoraproject.org/pub/epel/epel-release-latest-$m.noarch.rpm" >/dev/null 2>&1 || return 1
  dnf install -y -q dnf-plugins-core >/dev/null 2>&1 || true
  dnf config-manager --set-enabled crb >/dev/null 2>&1 || true
  dnf install -y -q "https://rpms.remirepo.net/enterprise/remi-release-$m.rpm" >/dev/null 2>&1
}

# AlmaLinux/Rocky: the same command names as on Debian (php8.3, php-fpm8.3), which the Git, SSH and
# Account tools addons look for. The server's own version points at the system PHP.
link_versions() {
  [ "$LP_FAMILY" = rhel ] || return 0
  local v n sys; sys=$(system_version)
  if [ -x /usr/bin/php ] && [ ! -e "/usr/bin/php$sys" ]; then ln -s /usr/bin/php "/usr/bin/php$sys"; fi
  if [ -x /usr/sbin/php-fpm ] && [ ! -e "/usr/sbin/php-fpm$sys" ]; then ln -s /usr/sbin/php-fpm "/usr/sbin/php-fpm$sys"; fi
  for v in $(extra_versions); do
    n=$(nodot "$v")
    [ -x "/opt/remi/php$n/root/usr/bin/php" ] && ln -sfn "/opt/remi/php$n/root/usr/bin/php" "/usr/bin/php$v"
    [ -x "/opt/remi/php$n/root/usr/sbin/php-fpm" ] && ln -sfn "/opt/remi/php$n/root/usr/sbin/php-fpm" "/usr/sbin/php-fpm$v"
  done
  return 0
}

# SELinux (enforcing hosts): Remi's collections get the contexts of the system paths, so their php-fpm
# runs like the system one.
remi_selinux() { # 83
  command -v selinuxenabled >/dev/null 2>&1 && selinuxenabled || return 0
  command -v semanage >/dev/null 2>&1 || dnf install -y -q policycoreutils-python-utils >/dev/null 2>&1 || return 0
  semanage fcontext -a -e / "/opt/remi/php$1/root" 2>/dev/null || true
  semanage fcontext -a -e /etc "/etc/opt/remi/php$1" 2>/dev/null || true
  semanage fcontext -a -e /var "/var/opt/remi/php$1" 2>/dev/null || true
  restorecon -R "/opt/remi/php$1" "/etc/opt/remi/php$1" "/var/opt/remi/php$1" 2>/dev/null || true
}

# Installs one more PHP version next to the server's own.
install_version() { # 8.2
  local v=$1 sys n
  sys=$(system_version)
  if [ "$LP_FAMILY" = rhel ]; then
    n=$(nodot "$v")
    if ! rpm -q "php$n-php-fpm" >/dev/null 2>&1; then
      add_remi_repo || { echo "Remi's repository (other PHP versions) could not be added." >&2; return 1; }
      dnf install -y -q "php$n-php-fpm" "php$n-php-cli" "php$n-php-mysqlnd" "php$n-php-gd" "php$n-php-mbstring" "php$n-php-xml" \
        "php$n-php-intl" "php$n-php-opcache" "php$n-php-pdo" "php$n-php-process" >/dev/null 2>&1 || { echo "PHP $v could not be installed." >&2; return 1; }
      dnf_try $(ext_packages "$v") || true
    fi
    remi_selinux "$n"
    link_versions
    [ -f "$(ver_poold "$v")/www.conf" ] && sed -i 's/^pm = dynamic/pm = ondemand/' "$(ver_poold "$v")/www.conf"
    systemctl enable --now "$(ver_svc "$v")" >/dev/null 2>&1
    return 0
  fi
  [ -x "/usr/sbin/php-fpm$v" ] && return 0
  add_php_repo
  DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 apt-get install -y -qq "php$v-fpm" "php$v-cli" "php$v-mysql" "php$v-curl" "php$v-gd" \
    "php$v-mbstring" "php$v-xml" "php$v-zip" "php$v-intl" >/dev/null 2>&1 || { echo "PHP $v could not be installed." >&2; return 1; }
  # shellcheck disable=SC2046
  apt_try $(ext_packages "$v") || true
  # The "php" command stays the server's own version.
  update-alternatives --set php "/usr/bin/php$sys" >/dev/null 2>&1 || true
  [ -f "/etc/php/$v/fpm/pool.d/www.conf" ] && sed -i 's/^pm = dynamic/pm = ondemand/' "/etc/php/$v/fpm/pool.d/www.conf"
  systemctl enable --now "php$v-fpm" >/dev/null 2>&1
}

# Version a domain uses ("" = the server's own).
domain_version() { [ -f "$DOMV" ] || return 0; awk -v d="$1" '$1 == d {print $3; exit}' "$DOMV" 2>/dev/null; }
# Versions an account uses on any of its domains.
user_versions() { [ -f "$DOMV" ] || return 0; awk -v u="$1" '$2 == u {print $3}' "$DOMV" 2>/dev/null | sort -u; }

num() { case "${1:-}" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }

members() { getent group litepanel-users | cut -d: -f4 | tr ',' '\n' | sed '/^$/d'; }

# Per-website PHP settings: $SITEINI/<domain> holds "key=value" lines. nginx hands them to
# PHP-FPM on every request (PHP_ADMIN_VALUE) through a map keyed by the site's first name.
SITEINI="${LP_DATA_DIR:-/var/lib/litepanel-addons/data/php}/site"
INIMAP=/etc/nginx/conf.d/litepanel-php-ini.conf
write_ini_map() {
  local f d k v body out
  out='# Managed by litePanel (PHP addon): PHP settings per website.
map $server_name $lp_php_admin {
    default "";'
  for f in "$SITEINI"/*; do
    [ -s "$f" ] || continue
    d=$(basename "$f"); body=""
    while IFS='=' read -r k v; do
      [[ "$k" =~ ^[a-z_.]+$ ]] && [[ "$v" =~ ^[A-Za-z0-9_/.+-]+$ ]] || continue
      body="$body$k=$v
"
    done < "$f"
    [ -n "$body" ] || continue
    out="$out
    \"$d\" \"${body%$'\n'}\";"
  done
  out="$out
}"
  printf '%s\n' "$out" > "$INIMAP.new" && mv -f "$INIMAP.new" "$INIMAP"
}

# Folders in the home are made by the account itself, never by root (it may have put a link in their place).
home_dir() { # user mode path
  runuser -u "$1" -- sh -c 'cd / && mkdir -p -- "$2" && chmod "$1" -- "$2"' sh "$2" "$3" ||
    echo "Could not prepare $3. Check what is there." >&2
}

write_pool() { # user [version]
  local u=$1 ver="${2:-}" mem up kids disable="" POOLD=$POOLD SOCKDIR=$SOCKDIR name=$1
  [ -f "$INIMAP" ] || write_ini_map
  if [ -n "$ver" ]; then POOLD=$(ver_poold "$ver"); SOCKDIR=$(ver_sockdir "$ver"); name="$u-$ver"; fi
  id "$u" >/dev/null 2>&1 || return 0
  mem=$(num "${LP_SETTING_MEMORY_LIMIT_MB:-}" 256)
  up=$(num "${LP_SETTING_UPLOAD_MB:-}" 64)
  kids=$(num "${LP_SETTING_MAX_CHILDREN:-}" 5)
  [ "${LP_SETTING_BLOCK_SHELL:-1}" = "1" ] && disable="exec,passthru,shell_exec,system,proc_open,popen,pcntl_exec"
  home_dir "$u" 700 "/home/$u/tmp"
  cat > "$POOLD/lp-$u.conf" <<CONF
; Managed by litePanel (PHP addon). Changes here are overwritten.
[lp-$u]
user = $u
group = $u
listen = $SOCKDIR/lp-$name.sock
listen.owner = $WEBUSER
listen.group = $WEBUSER
listen.mode = 0660
pm = ondemand
pm.max_children = $kids
pm.process_idle_timeout = 20s
pm.max_requests = 500
chdir = /home/$u
php_admin_value[open_basedir] = /home/$u/:/usr/share/php/:/dev/urandom
php_admin_value[upload_tmp_dir] = /home/$u/tmp
php_admin_value[session.save_path] = /home/$u/tmp
php_admin_value[sys_temp_dir] = /home/$u/tmp
php_admin_value[memory_limit] = ${mem}M
php_admin_value[upload_max_filesize] = ${up}M
php_admin_value[post_max_size] = ${up}M
php_admin_value[disable_functions] = $disable
php_admin_flag[expose_php] = off
php_admin_flag[log_errors] = on
php_admin_value[error_log] = /home/$u/logs/php-error.log
CONF
  home_dir "$u" 755 "/home/$u/logs"
  cat > "$SNIP/$name.conf" <<CONF
# Managed by litePanel (PHP addon).
# Also /index.php/some/path (PATH_INFO), which apps like Nextcloud and Joomla use.
location ~ \.php(?:$|/) {
    fastcgi_split_path_info ^(.+?\.php)(/.*)$;
    set \$lp_path_info \$fastcgi_path_info;
    try_files \$fastcgi_script_name =404;
    fastcgi_pass unix:$SOCKDIR/lp-$name.sock;
    fastcgi_index index.php;
    include fastcgi_params;
    fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
    fastcgi_param PATH_INFO \$lp_path_info;
    fastcgi_read_timeout 300;
    fastcgi_param PHP_ADMIN_VALUE \$lp_php_admin;
}
CONF
  echo 'rewrite ^ /index.php last;' > "$SNIP/$name-front.conf"
}

# Pools of the other versions this account uses; drops the ones it no longer uses.
sync_user_versions() { # user
  local u=$1 f v used
  used=" $(user_versions "$u" | tr '\n' ' ') "
  for v in $(extra_versions); do
    f="$(ver_poold "$v")/lp-$u.conf"
    [ -e "$f" ] || continue
    case "$used" in *" $v "*) ;; *) rm -f -- "$f" "$SNIP/$u-$v.conf" "$SNIP/$u-$v-front.conf" ;; esac
  done
  for v in $(user_versions "$u"); do write_pool "$u" "$v"; done
}

remove_pool() { # user (every version)
  rm -f "$POOLD/lp-$1.conf" "$SNIP/$1.conf" "$SNIP/$1-front.conf" /etc/php/*/fpm/pool.d/lp-"$1".conf /etc/opt/remi/php*/php-fpm.d/lp-"$1".conf "$SNIP/$1"-[0-9]*.conf
}

# Checks PHP-FPM and nginx, then reloads both.
apply() {
  local out v
  if ! out=$($FPM -t 2>&1); then echo "$out" >&2; return 1; fi
  systemctl reload "$SVC" 2>/dev/null || systemctl restart "$SVC"
  for v in $(extra_versions); do
    [ -x "/usr/sbin/php-fpm$v" ] || continue
    if ! out=$("/usr/sbin/php-fpm$v" -t 2>&1); then echo "$out" >&2; return 1; fi
    systemctl reload "$(ver_svc "$v")" 2>/dev/null || systemctl restart "$(ver_svc "$v")"
  done
  if ! out=$(nginx -t 2>&1); then echo "$out" >&2; return 1; fi
  systemctl reload nginx
}

# Asks the nginx addon to redraw one site.
nginx_render() {
  ( export LP_ADDON_DIR=/var/lib/litepanel-addons/installed/nginx LP_DATA_DIR=/var/lib/litepanel-addons/data/nginx
    . "$LP_ADDON_DIR/lib.sh"
    render "$1"
    apply )
}

# Tells the Account tools addon (when installed) to refresh the accounts' PATH (their PHP): one account, or all.
sync_path() { [ -x /usr/local/lib/litepanel/account-path ] && /usr/local/lib/litepanel/account-path sync "$@" >/dev/null 2>&1 || true; }

# Extensions apps commonly need besides the basics: PostgreSQL, SQLite, BCMath (Laravel) and Redis.
EXTRA_EXT="pgsql sqlite3 bcmath redis"
ext_packages() { # version -> its packages for EXTRA_EXT that are not installed yet
  local e p n
  if [ "$LP_FAMILY" = rhel ]; then
    # Remi's names; sqlite3 is part of php-pdo there.
    n=$(nodot "$1")
    for p in "php$n-php-pgsql" "php$n-php-bcmath" "php$n-php-pecl-redis6" "php$n-php-pecl-zip"; do
      rpm -q "$p" >/dev/null 2>&1 || echo "$p"
    done
    return 0
  fi
  for e in $EXTRA_EXT; do
    p="php$1-$e"
    dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'install ok installed' || echo "$p"
  done
}
# dnf install of several packages, one by one when that fails (AlmaLinux, Rocky).
dnf_try() {
  [ $# -gt 0 ] || return 0
  dnf install -y -q "$@" >/dev/null 2>&1 && return 0
  local p rc=0
  for p in "$@"; do dnf install -y -q "$p" >/dev/null 2>&1 || { echo "Could not install $p."; rc=1; }; done
  return $rc
}
# apt-get install of several packages; when that fails, one by one, so that one missing package
# (php8.1-redis without the Ondřej Surý repository...) never keeps the others out.
apt_try() {
  [ $# -gt 0 ] || return 0
  DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 apt-get install -y -qq "$@" >/dev/null 2>&1 && return 0
  local p rc=0
  for p in "$@"; do
    DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 apt-get install -y -qq "$p" >/dev/null 2>&1 || { echo "Could not install $p."; rc=1; }
  done
  return $rc
}

# ---- command-line tools: Composer and WP-CLI ----
# Every installed PHP gets the command-line extensions Composer needs (mbstring, iconv, zip, curl),
# and the ones apps commonly need (EXTRA_EXT), for the command line and PHP-FPM alike.
ensure_cli_extensions() {
  local v pk=""
  if [ "$LP_FAMILY" = rhel ]; then
    # iconv, curl and phar are part of php-common/php-cli there; zip comes from EPEL/Remi when offered.
    # php-pdo carries pdo_sqlite and sqlite3. Redis comes from EPEL/Remi when the PHP stream has it.
    dnf install -y -q php-cli php-mbstring php-xml unzip >/dev/null 2>&1 || true
    dnf install -y -q php-pgsql php-bcmath php-pdo >/dev/null 2>&1 || echo "Some PHP extensions (pgsql, bcmath, sqlite3) could not be installed."
    php -m 2>/dev/null | grep -qix zip || dnf install -y -q php-pecl-zip >/dev/null 2>&1 || true
    php -m 2>/dev/null | grep -qix redis || dnf install -y -q php-pecl-redis6 >/dev/null 2>&1 || dnf install -y -q php-pecl-redis5 >/dev/null 2>&1 \
      || echo "The PHP redis extension is not offered for this PHP on this system; skipped."
    systemctl try-restart php-fpm >/dev/null 2>&1 || true
    # Remi's other versions: the same extensions.
    for v in $(extra_versions); do
      # shellcheck disable=SC2046
      dnf_try $(ext_packages "$v") >/dev/null || true
      systemctl try-restart "$(ver_svc "$v")" >/dev/null 2>&1 || true
    done
    link_versions
    return 0
  fi
  for v in $(ls /etc/php 2>/dev/null); do
    [ -x "/usr/bin/php$v" ] || continue
    pk="$pk php$v-cli php$v-mbstring php$v-xml php$v-zip php$v-curl"
  done
  # shellcheck disable=SC2086
  DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 apt-get install -y -qq unzip $pk >/dev/null 2>&1 || echo "Some PHP command-line extensions could not be installed."
  pk=""
  for v in $(ls /etc/php 2>/dev/null); do
    [ -x "/usr/bin/php$v" ] || continue
    pk="$pk $(ext_packages "$v" | tr '\n' ' ')"
  done
  # shellcheck disable=SC2086
  apt_try $pk || echo "Some PHP extensions (pgsql, sqlite3, bcmath, redis) could not be installed."
  # A version whose extensions are installed but not switched on (a conf.d emptied by hand or by a
  # broken upgrade) gets every installed extension back, for the CLI and FPM alike: WordPress needs
  # mysqli, gd, intl and opcache as much as Composer needs mbstring.
  local m sapi mods
  for v in $(ls /etc/php 2>/dev/null); do
    [ -x "/usr/bin/php$v" ] || continue
    mods=$(ls "/etc/php/$v/mods-available" 2>/dev/null | sed -n 's/\.ini$//p')
    [ -n "$mods" ] || continue
    for sapi in cli fpm; do
      [ -d "/etc/php/$v/$sapi/conf.d" ] || continue
      for m in $mods; do
        # PDO drivers (pdo_pgsql, pdo_sqlite...) can't load without pdo: when the admin switched pdo
        # off, its drivers stay off too (a newly installed one would print a warning on every run).
        if [[ "$m" == pdo_* ]] && [ -e "/var/lib/php/modules/$v/$sapi/disabled_by_admin/pdo" ]; then
          if ls "/etc/php/$v/$sapi/conf.d/"*"-$m.ini" >/dev/null 2>&1; then phpdismod -v "$v" -s "$sapi" "$m" >/dev/null 2>&1 || true; fi
          continue
        fi
        ls "/etc/php/$v/$sapi/conf.d/"*"-$m.ini" >/dev/null 2>&1 && continue
        # An extension the admin switched off on purpose stays off.
        [ -e "/var/lib/php/modules/$v/$sapi/disabled_by_admin/$m" ] && continue
        phpenmod -v "$v" -s "$sapi" "$m" >/dev/null 2>&1 || true
      done
    done
    systemctl try-restart "php$v-fpm" >/dev/null 2>&1 || true
  done
  # Installing a version can move the "php" command: it stays the server's own.
  update-alternatives --set php "/usr/bin/php$(system_version)" >/dev/null 2>&1 || true
}

# The official Composer, checked against the checksum getcomposer.org publishes.
install_composer() {
  local tmp want got
  [ -x /usr/local/bin/composer ] && return 0
  command -v php >/dev/null || return 0
  tmp=$(mktemp)
  if curl -fsSL --max-time 120 -o "$tmp" https://getcomposer.org/download/latest-stable/composer.phar \
     && want=$(curl -fsSL --max-time 30 https://getcomposer.org/download/latest-stable/composer.phar.sha256 | awk '{print $1}') \
     && got=$(sha256sum "$tmp" | awk '{print $1}') && [ -n "$want" ] && [ "$want" = "$got" ]; then
    install -m 755 "$tmp" /usr/local/bin/composer
  else
    echo "Composer could not be downloaded or checked; skipped."
  fi
  rm -f "${tmp:?}"
}

# WP-CLI (moved here from the SSH addon), checked against the checksum the project publishes.
install_wpcli() {
  local tmp want got base=https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar
  [ -x /usr/local/bin/wp ] && return 0
  command -v php >/dev/null || return 0
  if ! php -m 2>/dev/null | grep -qix phar; then echo "wp-cli needs PHP with the Phar extension; skipped."; return 0; fi
  tmp=$(mktemp)
  if curl -fsSL --max-time 120 -o "$tmp" "$base/wp-cli.phar" && want=$(curl -fsSL --max-time 30 "$base/wp-cli.phar.sha512" | awk '{print $1}') && got=$(sha512sum "$tmp" | awk '{print $1}') && [ -n "$want" ] && [ "$want" = "$got" ]; then
    install -m 755 "$tmp" /usr/local/bin/wp
  else
    echo "wp-cli could not be downloaded or checked; skipped."
  fi
  rm -f "${tmp:?}"
}

install_cli_tools() { ensure_cli_extensions; install_composer; install_wpcli; }

. "$LP_ADDON_DIR/workers.sh"
