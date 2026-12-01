# Shared by the FTP addon scripts (Pure-FTPd with its own user list).
set -euo pipefail
cd /
PASSWD=/etc/pure-ftpd/pureftpd.passwd
PDB=/etc/pure-ftpd/pureftpd.pdb
# Where Pure-FTPd looks for it. The folder is shared (PostgreSQL and others read their keys
# there through the ssl-cert group): never change its permissions.
PEM=/etc/ssl/private/pure-ftpd.pem
TLS_DIR=/var/lib/litepanel/tls
LIST="$LP_DATA_DIR/accounts"   # login|user|folder

num() { case "${1:-}" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }
svc() { echo pure-ftpd; }
pp() { pure-pw "$@" -f "$PASSWD" -m; }   # -m: update the database every time

# The certificate FTP clients see: the panel's own (Let's Encrypt) when it has one, else a self-signed one.
write_pem() {
  [ -d /etc/ssl/private ] || install -d -m 710 /etc/ssl/private
  # FTP 1.0.0 and 1.0.1 set this folder to 700, which stops PostgreSQL (group ssl-cert)
  # from reading its key. Put back the system's own 710 when that is what happened.
  if [ "$(stat -c %a /etc/ssl/private)" = 700 ] && getent group ssl-cert >/dev/null && [ "$(stat -c %G /etc/ssl/private)" = ssl-cert ]; then
    chmod 710 /etc/ssl/private
    for u in $(systemctl list-units --type=service --state=failed --no-legend --plain 'postgresql*' 2>/dev/null | awk '{print $1}'); do
      systemctl reset-failed "$u" 2>/dev/null; systemctl restart "$u" 2>/dev/null || true
    done
  fi
  if [ -s "$TLS_DIR/cert.pem" ] && [ -s "$TLS_DIR/key.pem" ]; then
    cat "$TLS_DIR/key.pem" "$TLS_DIR/cert.pem" > "$PEM.new"
  else
    openssl req -x509 -nodes -newkey rsa:2048 -days 3650 -subj "/CN=$(hostname -f 2>/dev/null || hostname)" \
      -keyout "$PEM.new" -out "$PEM.new.crt" >/dev/null 2>&1
    cat "$PEM.new.crt" >> "$PEM.new"; rm -f "$PEM.new.crt"
  fi
  chmod 600 "$PEM.new"; mv -f "$PEM.new" "$PEM"
}

configure() {
  local lo hi
  lo=$(num "${LP_SETTING_PASSIVE_FROM:-}" 30000); hi=$(num "${LP_SETTING_PASSIVE_TO:-}" 30099)
  install -d -m 700 "$LP_DATA_DIR"; touch "$LIST"; chmod 600 "$LIST"
  touch "$PASSWD"; chmod 600 "$PASSWD"
  [ -f "$PDB" ] || pure-pw mkdb "$PDB" -f "$PASSWD"
  write_pem
  if [ -d /etc/pure-ftpd/conf ]; then
    # Debian and Ubuntu: one file per option, read by pure-ftpd-wrapper.
    local c=/etc/pure-ftpd/conf
    echo "$PDB" > $c/PureDB
    echo yes > $c/ChrootEveryone; echo yes > $c/NoAnonymous; echo yes > $c/DontResolve
    echo 1000 > $c/MinUID; echo 1 > $c/TLS; echo "$lo $hi" > $c/PassivePortRange
    rm -f $c/CertFile
    echo no > $c/PAMAuthentication; echo no > $c/UnixAuthentication
    echo 8 > $c/MaxClientsPerIP
    echo 1 > $c/CreateHomeDir; echo 133 022 > $c/Umask
    [ -n "${LP_SETTING_PUBLIC_IP:-}" ] && echo "$LP_SETTING_PUBLIC_IP" > $c/ForcePassiveIP || rm -f $c/ForcePassiveIP
    ln -sf ../conf/PureDB /etc/pure-ftpd/auth/40PureDB
    rm -f /etc/pure-ftpd/auth/65unix /etc/pure-ftpd/auth/70pam
  else
    # AlmaLinux and Rocky: one configuration file.
    local f=/etc/pure-ftpd/pure-ftpd.conf
    set_opt() { if grep -qE "^#?\s*$1\s" "$f"; then sed -i -E "s|^#?\s*$1\s.*|$1 $2|" "$f"; else echo "$1 $2" >> "$f"; fi; }
    set_opt PureDB "$PDB"; set_opt ChrootEveryone yes; set_opt NoAnonymous yes; set_opt DontResolve yes
    set_opt MinUID 1000; set_opt TLS 1; set_opt PassivePortRange "$lo $hi"; set_opt PAMAuthentication no
    set_opt UnixAuthentication no; set_opt CreateHomeDir yes; set_opt Umask "133:022"; set_opt CertFile "$PEM"
    set_opt MaxClientsPerIP 8
  fi
  systemctl enable "$(svc)" >/dev/null 2>&1 || true
  systemctl restart "$(svc)"
}

# A folder inside the account's home: "" for the whole home, or like sites/example.com/public.
check_folder() { # folder
  local f="${1#/}"; f="${f%/}"
  [ -z "$f" ] && { echo ""; return 0; }
  [[ "$f" =~ ^[A-Za-z0-9._/-]{1,200}$ ]] && [[ "/$f/" != *"/../"* ]] && [[ "/$f/" != *"/./"* ]] || return 1
  echo "$f"
}

rows_of() { awk -F'|' -v u="$1" '$2 == u' "$LIST" 2>/dev/null || true; }

remove_login() { # login
  pp userdel "$1" >/dev/null 2>&1 || true
  awk -F'|' -v l="$1" '$1 != l' "$LIST" > "$LIST.new" && mv -f "$LIST.new" "$LIST"; chmod 600 "$LIST"
}
