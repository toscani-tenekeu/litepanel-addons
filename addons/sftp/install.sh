#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
command -v sshd >/dev/null || { echo "OpenSSH server is not installed" >&2; exit 1; }
if ! grep -qE '^\s*Include\s+/etc/ssh/sshd_config.d/' /etc/ssh/sshd_config; then
  echo "/etc/ssh/sshd_config does not include sshd_config.d; add 'Include /etc/ssh/sshd_config.d/*.conf' at the top first." >&2
  exit 1
fi
write_conf
if ! reload_sshd; then rm -f "$CONF"; exit 1; fi
echo "SFTP is ready on port $(ssh_port). Accounts set a password or key on their SFTP page."
