# Shared by the SSH addon scripts.
set -euo pipefail
# Steps run as the account's user must not start in the root-only addon folder.
cd /
GROUP=litepanel-ssh
CONF=/etc/ssh/sshd_config.d/39-litepanel-ssh.conf
STATE=/etc/litepanel-ssh            # world-readable: per-account PATH data used by the login profile
SHELLW=/usr/local/lib/litepanel-ssh/shell   # login shell: /bin/bash with the account's own PATH
JAIL=/usr/local/lib/litepanel-ssh/jail      # the same inside a bubblewrap sandbox
DATA="${LP_DATA_DIR:-/var/lib/litepanel-addons/data/ssh}"
SHELLS="$DATA/shells"               # the shell each account had before SSH was turned on
NODE_ROOT=/opt/litepanel/node
PY_ROOT=/opt/litepanel/python
RB_ROOT=/opt/litepanel/ruby
APPS=/var/lib/litepanel-addons/data/runtimes/apps
PHPDOM=/var/lib/litepanel-addons/data/php/domains

valid_user() { [[ "${1:-}" =~ ^[a-z][a-z0-9]{2,15}$ ]]; }
ssh_port() { sshd -T 2>/dev/null | awk '/^port /{p=$2} END{print p}'; }
allow_pw() { [ "${LP_SETTING_ALLOW_PASSWORDS:-0}" = "1" ]; }
use_jail() { [ "${LP_SETTING_JAIL:-0}" = "1" ]; }
target_shell() { if use_jail; then echo "$JAIL"; else echo "$SHELLW"; fi; }
is_member() { id -nG "$1" 2>/dev/null | tr ' ' '\n' | grep -qx "$GROUP"; }

# ---------- sshd ----------

# Writes the config, checks it with sshd -t, and puts the old one back when it fails.
write_conf() {
  local pw=no kb=no old="" out
  allow_pw && { pw=yes; kb=yes; }
  if [ -f "$CONF" ]; then old=$(mktemp); cp -p "$CONF" "$old"; fi
  install -d -m 755 /etc/ssh/sshd_config.d /run/sshd
  cat > "$CONF" <<CONF
# Managed by litePanel (SSH addon). Read before 40-litepanel-sftp.conf: sshd keeps the
# first value it finds, so these accounts get a real shell instead of SFTP only.
Match Group $GROUP
    ForceCommand none
    ChrootDirectory none
    PermitTTY yes
    PubkeyAuthentication yes
    PasswordAuthentication $pw
    KbdInteractiveAuthentication $kb
    AllowTcpForwarding no
    AllowStreamLocalForwarding no
    GatewayPorts no
    AllowAgentForwarding no
    X11Forwarding no
    PermitTunnel no
    MaxAuthTries 4
    MaxSessions 4
Match all
CONF
  if ! out=$(sshd -t 2>&1); then
    echo "sshd refused the new SSH settings, nothing was changed: $out" >&2
    if [ -n "$old" ]; then cp -p "$old" "$CONF"; else rm -f "${CONF:?}"; fi
    [ -z "$old" ] || rm -f "${old:?}"
    return 1
  fi
  [ -z "$old" ] || rm -f "${old:?}"
}

reload_sshd() {
  install -d -m 755 /run/sshd
  # Ubuntu starts sshd per connection (ssh.socket): every new connection reads the config anyway.
  systemctl reload ssh 2>/dev/null || systemctl reload sshd 2>/dev/null || true
}

# Applies a config change safely: write (rolls back by itself), then reload.
apply_conf() { write_conf && reload_sshd; }

# ---------- accounts ----------

write_shells() {
  install -d -m 755 "$STATE/path" "$STATE/bin" "${SHELLW%/*}"
  # sshd runs the shell with -c "command", or with no argument for a login.
  cat > "$SHELLW" <<'P'
#!/bin/bash
# Managed by litePanel (SSH addon): /bin/bash with the account's own runtimes first in PATH.
f="/etc/litepanel-ssh/path/$(id -un 2>/dev/null)"
if [ -r "$f" ]; then PATH="$(cat "$f"):$PATH"; export PATH; fi
if [ $# -eq 0 ]; then exec /bin/bash -l; fi
exec /bin/bash "$@"
P
  chmod 755 "$SHELLW"
}

# What an account's PATH starts with: its PHP, Node.js, Python and Ruby versions.
write_path() { # user
  local u=$1 p v bin="$STATE/bin/$1" gen=/usr/local/lib/litepanel/account-path
  # With the Account tools addon the PATH comes from its file (/etc/litepanel/path/<user>, the same one the web Terminal
  # uses). The account itself cannot read /etc/litepanel, so the login shell reads a copy here.
  if [ -x "$gen" ] && "$gen" sync "$u" && [ -s "/etc/litepanel/path/$u" ]; then
    install -d -m 755 "$STATE/path"
    install -m 644 "/etc/litepanel/path/$u" "$STATE/path/$u"
    return 0
  fi
  install -d -m 755 "$bin"
  v=$(awk -v u="$u" '$2 == u {print $3; exit}' "$PHPDOM" 2>/dev/null || true)
  if [[ "$v" =~ ^[0-9]\.[0-9]+$ ]] && [ -x "/usr/bin/php$v" ]; then ln -sfn "/usr/bin/php$v" "$bin/php"; else rm -f "${bin:?}/php"; fi
  p="$bin"
  # Versions the account's apps use, else the newest installed.
  v=$(grep -rhoE '^runtime=Node\.js [0-9]+' "$APPS/$u" 2>/dev/null | head -1 | awk '{print $2}' || true)
  if [ -z "$v" ] || [ ! -d "$NODE_ROOT/$v/bin" ]; then v=$(ls "$NODE_ROOT" 2>/dev/null | sort -n | tail -1 || true); fi
  if [ -n "$v" ] && [ -d "$NODE_ROOT/$v/bin" ]; then p="$p:$NODE_ROOT/$v/bin"; fi
  v=$(grep -rhoE '^runtime=Python [0-9.]+' "$APPS/$u" 2>/dev/null | head -1 | awk '{print $2}' || true)
  if [ -n "$v" ] && [ -d "$PY_ROOT/$v/bin" ]; then p="$p:$PY_ROOT/$v/bin"; fi
  v=$(ls "$RB_ROOT" 2>/dev/null | sort -V | tail -1 || true)
  if [ -n "$v" ] && [ -d "$RB_ROOT/$v/bin" ]; then p="$p:$RB_ROOT/$v/bin"; fi
  printf '%s\n' "$p" > "$STATE/path/$u"
  chmod 644 "$STATE/path/$u"
}

set_shell() { # user
  local u=$1 cur t; t=$(target_shell)
  cur=$(getent passwd "$u" | cut -d: -f7)
  [ "$cur" = "$t" ] && return 0
  install -d -m 700 "$SHELLS"
  if [ ! -f "$SHELLS/$u" ] && [ "$cur" != "$SHELLW" ] && [ "$cur" != "$JAIL" ]; then printf '%s\n' "$cur" > "$SHELLS/$u"; fi
  usermod -s "$t" "$u"
}

restore_shell() { # user
  local u=$1 cur old
  cur=$(getent passwd "$u" | cut -d: -f7)
  if [ "$cur" = "$SHELLW" ] || [ "$cur" = "$JAIL" ]; then
    old=$(head -c 200 "$SHELLS/$u" 2>/dev/null || true)
    [ -n "$old" ] || old=/usr/sbin/nologin
    usermod -s "$old" "$u"
  fi
  rm -f "${SHELLS:?}/${u:?}"
}

add_member() {
  valid_user "$1" && id "$1" >/dev/null 2>&1 || return 0
  getent group "$GROUP" >/dev/null || groupadd -r "$GROUP"
  is_member "$1" || usermod -aG "$GROUP" "$1"
  write_path "$1"
  set_shell "$1"
}

remove_member() {
  valid_user "$1" || return 0
  if id "$1" >/dev/null 2>&1; then
    if is_member "$1"; then gpasswd -d "$1" "$GROUP" >/dev/null 2>&1 || true; fi
    restore_shell "$1"
    # Sessions already open end now.
    pkill -KILL -u "$1" -f '^sshd: ' 2>/dev/null || true
  fi
  rm -rf "${STATE:?}/bin/${1:?}" "${STATE:?}/path/${1:?}"
}

# user, status, comma- or space-separated list of turned-off features
sync_user() {
  local u=$1 status=$2 off=" $(echo "${3:-}" | tr ',' ' ') "
  case "$off" in *" ssh "*) remove_member "$u"; return 0 ;; esac
  if [ "$status" = active ]; then add_member "$u"; else remove_member "$u"; fi
}

sync_all() {
  local u status off
  while read -r u status off; do
    valid_user "$u" || continue
    sync_user "$u" "$status" "${off:-}" || echo "ssh: $u skipped" >&2
  done < <(litepanel accounts --features)
}

# The same decision for one account, from the panel's own records.
sync_one() { # user
  local line
  line=$(litepanel accounts --features | awk -v u="$1" '$1 == u {print; exit}')
  if [ -z "$line" ]; then remove_member "$1"; return 0; fi
  # shellcheck disable=SC2086
  set -- $line
  sync_user "$1" "$2" "${3:-}"
}

# ---------- tools, jail, fail2ban ----------

install_tools() {
  if ! command -v git >/dev/null; then
    if [ "${LP_FAMILY:-debian}" = rhel ]; then dnf install -y -q git; else apt-get install -y -qq git >/dev/null; fi
  fi
  if ! command -v composer >/dev/null; then
    if [ "${LP_FAMILY:-debian}" = rhel ]; then dnf install -y -q composer >/dev/null 2>&1 || echo "composer is not available from this distribution's packages; skipped."
    else apt-get install -y -qq composer >/dev/null 2>&1 || echo "composer could not be installed; skipped."; fi
  fi
  if command -v wp >/dev/null; then :
  elif ! command -v php >/dev/null || ! php -m 2>/dev/null | grep -qix phar; then
    echo "wp-cli needs PHP with the Phar extension; skipped."
  else
    local tmp want got base=https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar
    tmp=$(mktemp)
    if curl -fsSL -o "$tmp" "$base/wp-cli.phar" && want=$(curl -fsSL "$base/wp-cli.phar.sha512" | awk '{print $1}') && got=$(sha512sum "$tmp" | awk '{print $1}') && [ -n "$want" ] && [ "$want" = "$got" ]; then
      install -m 755 "$tmp" /usr/local/bin/wp
    else echo "wp-cli could not be downloaded or checked; skipped."; fi
    rm -f "${tmp:?}"
  fi
}

# Bubblewrap login shell: home read-write, system read-only without secrets, private /tmp and /proc.
write_jail() {
  if ! command -v bwrap >/dev/null; then
    if [ "${LP_FAMILY:-debian}" = rhel ]; then dnf install -y -q bubblewrap; else apt-get install -y -qq bubblewrap >/dev/null; fi
  fi
  # Ubuntu 24.04+ blocks user namespaces for programs without a profile.
  if [ "$(sysctl -n kernel.apparmor_restrict_unprivileged_userns 2>/dev/null || echo 0)" = 1 ] && command -v apparmor_parser >/dev/null; then
    cat > /etc/apparmor.d/litepanel-bwrap <<'A'
abi <abi/4.0>,
include <tunables/global>
profile litepanel-bwrap /usr/bin/bwrap flags=(unconfined) {
  userns,
}
A
    apparmor_parser -r /etc/apparmor.d/litepanel-bwrap
  fi
  install -d -m 755 "$(dirname "$JAIL")"
  cat > "$JAIL" <<'J'
#!/bin/bash
# Managed by litePanel (SSH addon): login shell for jailed accounts.
u=$(id -un); h=$(getent passwd "$u" | cut -d: -f6)
case "$u" in root|'') echo "not for this account" >&2; exit 1 ;; esac
[ -d "$h" ] || { echo "no home folder" >&2; exit 1; }
args=(--die-with-parent --unshare-pid --unshare-ipc --unshare-uts --cap-drop ALL)
for d in /bin /sbin /lib /lib32 /lib64 /usr /opt; do
  if [ -L "$d" ]; then args+=(--symlink "$(readlink "$d")" "$d"); elif [ -d "$d" ]; then args+=(--ro-bind "$d" "$d"); fi
done
args+=(--ro-bind /etc /etc --ro-bind /var /var)
# Secrets inside /etc and /var stay out of sight.
for d in /etc/ssh /etc/ssl/private /etc/litepanel /etc/letsencrypt /etc/mysql /etc/postgresql /etc/fail2ban /etc/nginx /etc/pure-ftpd /etc/opendkim /etc/dovecot /etc/postfix /etc/sudoers.d /var/lib/litepanel-addons /var/lib/litepanel /var/backups /var/mail /var/spool; do
  [ -d "$d" ] && args+=(--tmpfs "$d")
done
for f in /etc/shadow /etc/shadow- /etc/gshadow /etc/gshadow- /etc/sudoers; do [ -e "$f" ] && args+=(--ro-bind /dev/null "$f"); done
args+=(--dev /dev --proc /proc --tmpfs /tmp --tmpfs /run --tmpfs /root --tmpfs /home --bind "$h" "$h")
# Database sockets the account may use.
for s in /run/mysqld /run/postgresql /run/redis /run/mongodb; do [ -d "$s" ] && args+=(--bind "$s" "$s"); done
args+=(--chdir "$h" --setenv HOME "$h")
f="/etc/litepanel-ssh/path/$u"
if [ -r "$f" ]; then PATH="$(cat "$f"):$PATH"; export PATH; fi
if [ $# -eq 0 ]; then set -- -l; fi
exec bwrap "${args[@]}" /bin/bash "$@"
J
  chmod 755 "$JAIL"
}

fail2ban_jail() {
  [ -d /etc/fail2ban ] || return 0
  install -d /etc/fail2ban/jail.d
  printf '# Managed by litePanel (SSH addon).\n[sshd]\nenabled = true\n' > /etc/fail2ban/jail.d/litepanel-ssh.local
  if systemctl is-active --quiet fail2ban; then fail2ban-client reload >/dev/null 2>&1 || true; fi
}
