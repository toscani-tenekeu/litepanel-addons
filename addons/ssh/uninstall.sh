#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for u in $(getent group "$GROUP" | cut -d: -f4 | tr ',' ' '); do remove_member "$u" || true; done
rm -f "${CONF:?}"
reload_sshd || true
rm -f /etc/fail2ban/jail.d/litepanel-ssh.local /etc/apparmor.d/litepanel-bwrap
rm -rf "${STATE:?}" "${JAIL%/*}"
groupdel "$GROUP" 2>/dev/null || true
echo "SSH access turned off. Accounts are back to what they had before."
