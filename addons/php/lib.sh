# Shared by the PHP addon scripts.
set -euo pipefail

SNIP=/etc/nginx/litepanel/php

detect() {
  if [ "$LP_FAMILY" = rhel ]; then
    POOLD=/etc/php-fpm.d; SVC=php-fpm; SOCKDIR=/run/php-fpm; WEBUSER=nginx; FPM=php-fpm
  else
    local v; v=$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')
    POOLD=/etc/php/$v/fpm/pool.d; SVC=php$v-fpm; SOCKDIR=/run/php; WEBUSER=www-data; FPM=php-fpm$v
  fi
}

num() { case "${1:-}" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }

members() { getent group litepanel-users | cut -d: -f4 | tr ',' '\n' | sed '/^$/d'; }

write_pool() { # user
  local u=$1 mem up kids disable=""
  id "$u" >/dev/null 2>&1 || return 0
  mem=$(num "${LP_SETTING_MEMORY_LIMIT_MB:-}" 256)
  up=$(num "${LP_SETTING_UPLOAD_MB:-}" 64)
  kids=$(num "${LP_SETTING_MAX_CHILDREN:-}" 5)
  [ "${LP_SETTING_BLOCK_SHELL:-1}" = "1" ] && disable="exec,passthru,shell_exec,system,proc_open,popen,pcntl_exec"
  install -d -m 700 -o "$u" -g "$u" "/home/$u/tmp"
  cat > "$POOLD/lp-$u.conf" <<CONF
; Managed by litePanel (PHP addon). Changes here are overwritten.
[lp-$u]
user = $u
group = $u
listen = $SOCKDIR/lp-$u.sock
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
CONF
  cat > "$SNIP/$u.conf" <<CONF
# Managed by litePanel (PHP addon).
# Also /index.php/some/path (PATH_INFO), which apps like Nextcloud and Joomla use.
location ~ \.php(?:$|/) {
    fastcgi_split_path_info ^(.+?\.php)(/.*)$;
    set \$lp_path_info \$fastcgi_path_info;
    try_files \$fastcgi_script_name =404;
    fastcgi_pass unix:$SOCKDIR/lp-$u.sock;
    fastcgi_index index.php;
    include fastcgi_params;
    fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
    fastcgi_param PATH_INFO \$lp_path_info;
    fastcgi_read_timeout 300;
}
CONF
  echo 'rewrite ^ /index.php last;' > "$SNIP/$u-front.conf"
}

remove_pool() { # user
  rm -f "$POOLD/lp-$1.conf" "$SNIP/$1.conf" "$SNIP/$1-front.conf"
}

# Checks PHP-FPM and nginx, then reloads both.
apply() {
  local out
  if ! out=$($FPM -t 2>&1); then echo "$out" >&2; return 1; fi
  systemctl reload "$SVC" 2>/dev/null || systemctl restart "$SVC"
  if ! out=$(nginx -t 2>&1); then echo "$out" >&2; return 1; fi
  systemctl reload nginx
}
