# Shared by the SFTP addon scripts.
set -euo pipefail
# Steps run as the account's user must not start in the root-only addon folder.
cd /
CONF=/etc/ssh/sshd_config.d/40-litepanel-sftp.conf

write_conf() {
  local pw=no
  [ "${LP_SETTING_PASSWORDS:-1}" = "1" ] && pw=yes
  install -d -m 755 /etc/ssh/sshd_config.d
  cat > "$CONF" <<CONF
# Managed by litePanel (SFTP addon).
# Hosting accounts may only use SFTP, starting in their home folder.
Match Group litepanel-users
    ForceCommand internal-sftp -d /home/%u
    PasswordAuthentication $pw
    AllowTcpForwarding no
    AllowAgentForwarding no
    X11Forwarding no
    PermitTunnel no
    PermitTTY no
Match all
CONF
}

reload_sshd() {
  local out
  # Ubuntu starts sshd on demand (ssh.socket), so this folder may not exist yet.
  install -d -m 755 /run/sshd
  if ! out=$(sshd -t 2>&1); then echo "$out" >&2; return 1; fi
  # With socket activation every new connection reads the config anyway.
  systemctl reload ssh 2>/dev/null || systemctl reload sshd 2>/dev/null || true
}

ssh_port() { sshd -T 2>/dev/null | awk '/^port /{print $2; exit}'; }
