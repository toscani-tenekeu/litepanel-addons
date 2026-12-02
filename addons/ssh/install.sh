#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
command -v sshd >/dev/null || { echo "OpenSSH server is not installed" >&2; exit 1; }
if ! grep -qE '^\s*Include\s+/etc/ssh/sshd_config.d/' /etc/ssh/sshd_config; then
  echo "/etc/ssh/sshd_config does not include sshd_config.d; add 'Include /etc/ssh/sshd_config.d/*.conf' at the top first." >&2
  exit 1
fi
command -v litepanel >/dev/null || { echo "litepanel command not found" >&2; exit 1; }
groupadd -f -r "$GROUP"
install -d -m 700 "$SHELLS"
install_tools
write_shells
if use_jail; then write_jail; fi
apply_conf
sync_all
fail2ban_jail
echo "SSH is ready on port $(ssh_port): accounts whose package allows it can sign in with their SSH key."
