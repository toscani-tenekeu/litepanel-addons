# Shared by the SSL addon scripts.
set -euo pipefail

SNIP=/etc/nginx/litepanel/ssl
ACME=/var/lib/litepanel-acme
CERTS="$LP_DATA_DIR/certs"
NGX=/var/lib/litepanel-addons/data/nginx   # the nginx addon's site list
NOAUTO="$LP_DATA_DIR/noauto"       # a file per domain whose certificate was removed: do not get a new one by itself
REDIR="$LP_DATA_DIR/redirect"      # a file per domain holding "on" or "off": overrides the HTTPS redirect setting
PANEL_TLS=/var/lib/litepanel/tls   # the panel's own certificate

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

# Does http:// go to https:// for this domain? Its own choice wins over the setting.
redirect_on() { # domain
  local v=""
  [ -f "$REDIR/$1" ] && v=$(cat "$REDIR/$1")
  case "$v" in on) return 0 ;; off) return 1 ;; esac
  [ "${LP_SETTING_FORCE_HTTPS:-1}" = "1" ]
}

# Names that belong to the panel itself: this server's hostname and the names on the panel's own certificate.
is_panel_host() { # domain
  local d=$1 h
  for h in "$(hostname -f 2>/dev/null || true)" "$(hostname 2>/dev/null || true)"; do
    [ -n "$h" ] && [ "$h" = "$d" ] && return 0
  done
  if [ -s "$PANEL_TLS/cert.pem" ]; then
    openssl x509 -in "$PANEL_TLS/cert.pem" -noout -ext subjectAltName 2>/dev/null | tr ',' '\n' | sed -n 's/^ *DNS://p' | grep -qxF "$d" && return 0
  fi
  return 1
}

# Facts about one certificate, read into C_* variables. One openssl call is enough for the list
# (it runs for every site, so it must stay fast); the key type needs a second one: pass "full".
cert_facts() { # domain [full]
  local d=$1 f="$CERTS/$1/fullchain.pem" out end endt start algo bits txt
  C_STATE=none; C_END=""; C_START=""; C_LEFT=""; C_ISSUER=""; C_SANS=""; C_KEY=""; C_STATUS=None
  [ -s "$f" ] || return 0
  out=$(openssl x509 -in "$f" -noout -enddate -startdate -issuer -ext subjectAltName 2>/dev/null) || true
  end=$(printf '%s\n' "$out" | sed -n 's/^notAfter=//p')
  [ -n "$end" ] || return 0
  endt=$(date -d "$end" +%s 2>/dev/null || echo 0)
  C_LEFT=$(( (endt - $(date +%s)) / 86400 ))
  [ "$(( endt - $(date +%s) ))" -lt 0 ] && [ "$C_LEFT" -ge 0 ] && C_LEFT=-1
  C_END=$(date -d "@$endt" '+%Y-%m-%d')
  start=$(printf '%s\n' "$out" | sed -n 's/^notBefore=//p')
  C_START=$(date -d "$start" '+%Y-%m-%d' 2>/dev/null || true)
  C_ISSUER=$(printf '%s\n' "$out" | sed -n 's/^issuer=.*CN *= *\([^,\/]*\).*/\1/p' | head -1) || true
  [ -n "$C_ISSUER" ] || C_ISSUER=$(printf '%s\n' "$out" | sed -n 's/^issuer=.*O *= *\([^,\/]*\).*/\1/p' | head -1) || true
  C_SANS=$(printf '%s\n' "$out" | tr ',' '\n' | sed -n 's/^ *DNS://p' | tr '\n' ' ' | sed 's/ *$//') || true
  [ -n "$C_SANS" ] || C_SANS=$d
  if [ "${2:-}" = full ]; then
    txt=$(openssl x509 -in "$f" -noout -text 2>/dev/null) || true
    algo=$(printf '%s\n' "$txt" | sed -n 's/.*Public Key Algorithm: *//p' | head -1)
    bits=$(printf '%s\n' "$txt" | sed -n 's/.*Public-Key: (\([0-9]*\) bit).*/\1/p' | head -1)
    case "$algo" in rsaEncryption) algo=RSA ;; id-ecPublicKey) algo=ECDSA ;; esac
    C_KEY="$algo $bits"
  fi
  if [ "$C_LEFT" -lt 0 ]; then C_STATUS=Expired; elif [ "$C_LEFT" -le 14 ]; then C_STATUS=Expiring; else C_STATUS=Active; fi
  if [ -f "$CERTS/$d/custom" ]; then C_STATE=custom; else C_STATE=auto; fi
}

write_snippet() { # domain
  local d=$1 dir="$CERTS/$1" h2 redirect=""
  [ -s "$dir/fullchain.pem" ] || return 0
  h2=$(http2_style)
  redirect_on "$d" && redirect='if ($scheme = http) { return 301 https://$host$request_uri; }'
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
  rm -f "$NOAUTO/$d"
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

# The account's own website, or stop with a message.
own_site() { # domain
  case " ${LP_DOMAINS:-} " in *" $1 "*) ;; *) echo "This domain is not yours." >&2; return 1 ;; esac
  [ -f "$NGX/sites/$1" ] || { echo "$1 has no website." >&2; return 1; }
}
