#!/bin/bash
# Signs the account into webmail as this mailbox, without its password: a random extra
# password Dovecot accepts for 8 hours, handed to SnappyMail as a one-time SSO link.
. "$LP_ADDON_DIR/lib.sh"
addr="$LP_ROW_ID"
[ "$(mb_user "$addr")" = "$LP_USER" ] || { echo "Not your email account." >&2; exit 1; }
W=/var/lib/litepanel-webmail/www; NG=/etc/nginx/conf.d/litepanel-webmail.conf
[ -f "$W/index.php" ] && [ -f "$NG" ] || { echo "Install the Webmail addon to sign in with one click." >&2; exit 1; }
SSO="$DV/sso"
[ -f "$SSO" ] || install -m 640 -o root -g dovecot /dev/null "$SSO"
# Dovecot takes one line per address: reuse the one still valid, so open tabs keep working.
tok=$(A="$addr" awk -F: '$1==ENVIRON["A"] {sub(/^\{PLAIN\}/, "", $2); print $2; exit}' "$SSO")
if [ -z "$tok" ]; then
  tok=$(genpass 40)
  echo "$addr:{PLAIN}$tok" >> "$SSO"
  systemd-run --quiet --collect --on-active=8h --unit="lp-mailsso-$(genpass 10 | tr 'A-Z' 'a-z')" \
    /usr/bin/sed -i "/:{PLAIN}$tok\$/d" "$SSO" >/dev/null 2>&1 || true
fi
hash=$(cd "$W" && runuser -u lpwebmail -- env E="$addr" P="$tok" php -r '$_ENV["SNAPPYMAIL_INCLUDE_AS_API"] = true; require "index.php"; echo \RainLoop\Api::CreateUserSsoHash(getenv("E"), getenv("P"));' 2>/dev/null | tail -1)
[[ "$hash" =~ ^[a-f0-9]{20,}$ ]] || { echo "Webmail could not prepare the sign-in." >&2; exit 1; }
host=$(awk '$1=="server_name"{gsub(";","",$2); print $2; exit}' "$NG")
scheme=http; grep -q 'listen 443' "$NG" && scheme=https
echo "$scheme://$host/?Sso&hash=$hash"
