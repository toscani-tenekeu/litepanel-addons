#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
systemctl disable --now postfix dovecot opendkim 2>/dev/null || true
rm -f -- /etc/dovecot/conf.d/99-litepanel.conf
sed -i 's/^#\(!include auth-system.conf.ext\)  # off: litePanel mailboxes only/\1/' /etc/dovecot/conf.d/10-auth.conf 2>/dev/null || true
echo "Mail stopped. Mail files in /home/<user>/mail and the settings were kept."
