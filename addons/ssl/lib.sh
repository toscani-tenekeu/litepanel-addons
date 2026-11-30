# Shared by the SSL addon scripts.
set -euo pipefail

SNIP=/etc/nginx/litepanel/ssl
ACME=/var/lib/litepanel-acme
CERTS="$LP_DATA_DIR/certs"
NGX=/var/lib/litepanel-addons/data/nginx   # the nginx addon's site list

resolves() { getent ahosts "$1" >/dev/null 2>&1; }

# The names one certificate should cover: the site, its aliases, and www. for each when wanted.
names_for() { # domain
  local d=$1 n out=""
  local all="$d"
  if [ -d "$NGX/aliases/$d" ]; then
    for a in "$NGX/aliases/$d"/*; do if [ -e "$a" ]; then all="$all $(basename "$a")"; fi; done
  fi
  for n in $all; do
    resolves "$n" && out="$out $n"
    if [ "${LP_SETTING_INCLUDE_WWW:-1}" = "1" ] && [ "${n#www.}" = "$n" ] && resolves "www.$n"; then out="$out www.$n"; fi
  done
  echo $out
}

http2_style() { # "on" for nginx >= 1.25.1, else "listen"
  local v; v=$(nginx -v 2>&1 | sed -n 's/.*nginx\/\([0-9.]*\).*/\1/p')
  if [ "$(printf '%s\n1.25.1\n' "$v" | sort -V | head -1)" = "1.25.1" ]; then echo on; else echo listen; fi
}

write_snippet() { # domain
  local d=$1 dir="$CERTS/$1" h2 redirect=""
  [ -s "$dir/fullchain.pem" ] || return 0
  h2=$(http2_style)
  [ "${LP_SETTING_FORCE_HTTPS:-1}" = "1" ] && redirect='if ($scheme = http) { return 301 https://$host$request_uri; }'
  install -d -m 755 "$SNIP"
  {
    echo "# Managed by litePanel (SSL addon)."
    if [ "$h2" = on ]; then
      echo "listen 443 ssl;"; echo "listen [::]:443 ssl;"; echo "http2 on;"
    else
      echo "listen 443 ssl http2;"; echo "listen [::]:443 ssl http2;"
    fi
    echo "ssl_certificate $dir/fullchain.pem;"
    echo "ssl_certificate_key $dir/privkey.pem;"
    echo "ssl_protocols TLSv1.2 TLSv1.3;"
    echo "ssl_session_cache shared:litepanel_ssl:10m;"
    echo "ssl_session_timeout 1d;"
    if [ -n "$redirect" ]; then echo "$redirect"; fi
  } > "$SNIP/$d.conf"
}

issue() { # domain
  local d=$1 names flags=()
  names=$(names_for "$d")
  if [ -z "$names" ]; then
    echo "Skipped $d: it does not point anywhere yet. Use \"Get missing certificates\" once DNS is set."
    return 0
  fi
  [ -n "${LP_SETTING_EMAIL:-}" ] && flags+=(--email "$LP_SETTING_EMAIL")
  [ "${LP_SETTING_STAGING:-0}" = "1" ] && flags+=(--staging)
  install -d -m 755 "$ACME"
  # The certificate is stored under the site's own name, even if only www. resolves.
  # Explicit: callers use "issue ... || ...", which turns off set -e inside this function.
  litepanel cert issue --webroot "$ACME" --dir "$CERTS" "${flags[@]}" $names || return 1
  local first=${names%% *}
  if [ "$first" != "$d" ]; then
    rm -rf "$CERTS/$d"; mv "$CERTS/$first" "$CERTS/$d"
  fi
  write_snippet "$d" || return 1
  reload_nginx || return 1
  echo "HTTPS is on for: $names"
}

reload_nginx() {
  local out
  if ! out=$(nginx -t 2>&1); then echo "$out" >&2; return 1; fi
  systemctl reload nginx
}

sites() { local f; for f in "$NGX/sites"/*; do if [ -e "$f" ]; then basename "$f"; fi; done; }
