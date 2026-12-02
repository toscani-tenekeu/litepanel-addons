# Shared by the mail addon scripts.
set -euo pipefail
cd /

MB="$LP_DATA_DIR/mailboxes"   # address|user|quota_mb|hash|suspended(0/1)
FW="$LP_DATA_DIR/forwarders"  # address|user|destinations (comma separated)
CA="$LP_DATA_DIR/catchall"    # domain|user|destination
AR="$LP_DATA_DIR/autoresponders"  # autoresponders/<address>: subject, days, message
PF=/etc/postfix/litepanel
DV=/etc/dovecot/litepanel
DKIM=/etc/opendkim/litepanel

num() { case "${1:-}" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }
mailhost() {
  local h="${LP_SETTING_HOSTNAME:-}"
  [ -n "$h" ] || h=$(hostname -f 2>/dev/null || hostname)
  echo "${h%.}"
}
genpass() { head -c 96 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-${1:-16}; }
hash_pass() { printf '%s' "$1" | openssl passwd -6 -stdin; }
valid_addr() { [[ "$1" =~ ^[a-z0-9][a-z0-9._+-]{0,63}@[a-z0-9]([a-z0-9.-]*[a-z0-9])?$ ]]; }
owned_domain() { case " ${LP_DOMAINS:-} " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }

# Fields of one mailbox line.
mb_get() { awk -F'|' -v a="$1" '$1==a' "$MB" 2>/dev/null | head -1; }
mb_user() { mb_get "$1" | cut -d'|' -f2; }

# Dovecot 2.4 (Debian 13 and newer) has a different config syntax than 2.3.
dovecot24() {
  local v; v=$(dovecot --version 2>/dev/null | cut -d' ' -f1)
  [ "$(printf '%s\n2.4\n' "$v" | sort -V | head -1)" = "2.4" ]
}

ensure_files() {
  install -d -m 700 "$LP_DATA_DIR"
  touch "$MB" "$FW" "$CA"; chmod 600 "$MB" "$FW" "$CA"; install -d -m 700 "$AR"
  install -d -m 755 "$PF"
  install -d -m 750 -o root -g dovecot "$DV"
  [ -f "$DV/sso" ] || install -m 640 -o root -g dovecot /dev/null "$DV/sso"
}

# Rebuilds Postfix maps, the Dovecot user list and DKIM tables from the registry, then reloads.
regen() {
  ensure_files
  local tmpd addr user quota hash susp dest d l uid gid extra
  tmpd=$(mktemp -d)
  : > "$tmpd/domains"; : > "$tmpd/mailboxes"; : > "$tmpd/senders"; : > "$tmpd/aliases"; : > "$tmpd/users"
  while IFS='|' read -r addr user quota hash susp; do
    [ -n "${addr:-}" ] || continue
    uid=$(id -u "$user" 2>/dev/null) || continue
    gid=$(id -g "$user")
    d=${addr#*@}; l=${addr%@*}
    echo "$d OK" >> "$tmpd/domains"
    echo "$addr OK" >> "$tmpd/mailboxes"
    echo "$addr $addr" >> "$tmpd/senders"
    # Real mailboxes win over a catch-all of their domain.
    echo "$addr $addr" >> "$tmpd/aliases"
    if dovecot24; then extra="userdb_quota_storage_size=${quota}M"; else extra="userdb_quota_rule=*:storage=${quota}M"; fi
    [ "$susp" = 1 ] && extra="$extra nologin=y reason=This_account_is_suspended"
    echo "$addr:{SHA512-CRYPT}$hash:$uid:$gid::/home/$user/mail/$d/$l::$extra" >> "$tmpd/users"
  done < "$MB"
  while IFS='|' read -r addr user dest; do
    [ -n "${addr:-}" ] || continue
    echo "${addr#*@} OK" >> "$tmpd/domains"
    echo "$addr $dest" >> "$tmpd/aliases"
  done < "$FW"
  # Catch-all: anything else @domain goes to one address.
  while IFS='|' read -r d user dest; do
    [ -n "${d:-}" ] || continue
    echo "@$d $dest" >> "$tmpd/aliases"
  done < "$CA"
  sort -u -o "$tmpd/domains" "$tmpd/domains"
  for f in domains mailboxes senders aliases; do install -m 644 "$tmpd/$f" "$PF/$f"; done
  install -m 640 -o root -g dovecot "$tmpd/users" "$DV/users"
  # DKIM: one key per mail domain.
  install -d -m 750 -o opendkim -g opendkim "$DKIM" "$DKIM/keys"
  : > "$tmpd/kt"; : > "$tmpd/st"
  local dd
  while read -r dd _; do
    [ -n "$dd" ] || continue
    d=$dd
    if [ ! -f "$DKIM/keys/$d/default.private" ]; then
      install -d -m 750 -o opendkim -g opendkim "$DKIM/keys/$d"
      opendkim-genkey -b 2048 -d "$d" -D "$DKIM/keys/$d" -s default
      chown opendkim:opendkim "$DKIM/keys/$d"/default.*
      chmod 600 "$DKIM/keys/$d/default.private"
    fi
    echo "default._domainkey.$d $d:default:$DKIM/keys/$d/default.private" >> "$tmpd/kt"
    echo "*@$d default._domainkey.$d" >> "$tmpd/st"
  done < "$tmpd/domains"
  # Keys of domains that no longer have mail.
  local kd
  for kd in "$DKIM/keys"/*/; do
    [ -d "$kd" ] || continue
    dd=$(basename "$kd")
    if ! grep -qx "$dd OK" "$tmpd/domains"; then
      find "$kd" -maxdepth 1 -type f -delete
      rmdir "$kd" 2>/dev/null || true
    fi
  done
  install -m 640 -o opendkim -g opendkim "$tmpd/kt" "$DKIM/KeyTable"
  install -m 640 -o opendkim -g opendkim "$tmpd/st" "$DKIM/SigningTable"
  rm -rf -- "${tmpd:?}"
  postfix reload >/dev/null 2>&1 || systemctl reload postfix
  systemctl reload opendkim 2>/dev/null || systemctl restart opendkim
  autoconfig_write || true
}

# Thunderbird (autoconfig.<domain>) and Outlook (autodiscover.<domain>) find the settings by
# themselves: nginx answers for these names on every mail domain. Own file, so the nginx
# addon never overwrites it. Skipped when nginx is not here.
AUTOCONF=/etc/nginx/conf.d/litepanel-mail-autoconfig.conf
autoconfig_write() {
  command -v nginx >/dev/null 2>&1 && [ -d /etc/nginx/conf.d ] || return 0
  local h d out="" prev=""
  h=$(mailhost)
  for d in $(awk '{print $1}' "$PF/domains" 2>/dev/null | sort -u); do
    out="$out
server {
    listen 80;
    listen [::]:80;
    server_name autoconfig.$d autodiscover.$d;
    default_type application/xml;
    location = /mail/config-v1.1.xml {
        return 200 '<?xml version=\"1.0\" encoding=\"UTF-8\"?><clientConfig version=\"1.1\"><emailProvider id=\"$d\"><domain>$d</domain><displayName>$d mail</displayName><displayShortName>$d</displayShortName><incomingServer type=\"imap\"><hostname>$h</hostname><port>993</port><socketType>SSL</socketType><authentication>password-cleartext</authentication><username>%EMAILADDRESS%</username></incomingServer><incomingServer type=\"pop3\"><hostname>$h</hostname><port>995</port><socketType>SSL</socketType><authentication>password-cleartext</authentication><username>%EMAILADDRESS%</username></incomingServer><outgoingServer type=\"smtp\"><hostname>$h</hostname><port>587</port><socketType>STARTTLS</socketType><authentication>password-cleartext</authentication><username>%EMAILADDRESS%</username></outgoingServer></emailProvider></clientConfig>';
    }
    location ~* ^/autodiscover/autodiscover\\.xml\$ {
        return 200 '<?xml version=\"1.0\" encoding=\"utf-8\"?><Autodiscover xmlns=\"http://schemas.microsoft.com/exchange/autodiscover/responseschema/2006\"><Response xmlns=\"http://schemas.microsoft.com/exchange/autodiscover/outlook/responseschema/2006a\"><Account><AccountType>email</AccountType><Action>settings</Action><Protocol><Type>IMAP</Type><Server>$h</Server><Port>993</Port><SSL>on</SSL><SPA>off</SPA><AuthRequired>on</AuthRequired></Protocol><Protocol><Type>SMTP</Type><Server>$h</Server><Port>587</Port><SSL>on</SSL><Encryption>TLS</Encryption><SPA>off</SPA><AuthRequired>on</AuthRequired></Protocol></Account></Response></Autodiscover>';
    }
    location / { return 404; }
}"
  done
  if [ -z "$out" ]; then rm -f "$AUTOCONF"; else
    [ -f "$AUTOCONF" ] && prev=$(cat "$AUTOCONF")
    printf '# Managed by litePanel (mail addon): mail client auto-setup.%s\n' "$out" > "$AUTOCONF.new"
    mv -f "$AUTOCONF.new" "$AUTOCONF"
    if ! nginx -t >/dev/null 2>&1; then
      # Never leave nginx broken: put the previous file back.
      if [ -n "$prev" ]; then printf '%s\n' "$prev" > "$AUTOCONF"; else rm -f "$AUTOCONF"; fi
      return 0
    fi
  fi
  systemctl reload nginx >/dev/null 2>&1 || true
}

# The account's mail folder, made by the account's own user.
make_maildir() { # user domain local
  runuser -u "$1" -- sh -c 'umask 077; mkdir -p "$1/mail/$2/$3"' sh "/home/$1" "$2" "$3"
}

json() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }

# The DNS addon's helpers, when it is installed.
dns_ready() { [ -f /var/lib/litepanel-addons/installed/dns/lib.sh ]; }

# Sieve text: a quoted string, and a multi-line "text:" block (dot-stuffed).
sieve_q() { printf '"%s"' "$(printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g')"; }
sieve_text() { printf 'text:\n%s\n.\n' "$(printf '%s' "$1" | sed 's/^\./../')"; }

# Writes (or removes) a mailbox's own Sieve script: its autoresponder, if any.
write_sieve() { # address
  local a=$1 user d l home f
  user=$(mb_user "$a"); [ -n "$user" ] || return 0
  d=${a#*@}; l=${a%@*}; home="/home/$user/mail/$d/$l"
  f="$AR/$a"
  runuser -u "$user" -- mkdir -p "$home/sieve"
  if [ -f "$f" ]; then
    local subj days msg
    subj=$(sed -n 's/^subject=//p' "$f" | head -1); days=$(sed -n 's/^days=//p' "$f" | head -1)
    msg=$(sed -n '/^message=/,$p' "$f" | sed '1s/^message=//')
    {
      echo '# Managed by litePanel (mail addon): autoresponder.'
      echo 'require ["vacation"];'
      printf 'vacation :days %s :addresses [%s] :subject %s %s\n;\n' "${days:-1}" "$(sieve_q "$a")" "$(sieve_q "$subj")" "$(sieve_text "$msg")"
    } | runuser -u "$user" -- sh -c 'cat > "$1"' sh "$home/sieve/litepanel.sieve"
    runuser -u "$user" -- ln -sfn sieve/litepanel.sieve "$home/.dovecot.sieve"
  else
    runuser -u "$user" -- rm -f "$home/.dovecot.sieve" "$home/sieve/litepanel.sieve" "$home/sieve/litepanel.svbin"
  fi
}
