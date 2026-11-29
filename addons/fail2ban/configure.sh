#!/bin/bash
. "$LP_ADDON_DIR/common.sh"
write_config
systemctl restart fail2ban
for _ in 1 2 3 4 5 6 7 8 9 10; do fail2ban-client ping >/dev/null 2>&1 && break; sleep 1; done
fail2ban-client status
