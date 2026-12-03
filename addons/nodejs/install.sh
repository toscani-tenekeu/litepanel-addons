#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
install -d -m 755 /opt/litepanel "$NODE_ROOT"
install -d -m 700 "$APPS"
# SELinux (AlmaLinux, Rocky): nginx may connect to the apps' local ports.
if command -v selinuxenabled >/dev/null 2>&1 && selinuxenabled; then setsebool -P httpd_can_network_connect 1 2>/dev/null || true; fi
# Only the default version now; the others install the first time an app picks them.
install_node "$(default_node)"
adopt_old_apps
sync_path
echo "Node.js offered: $(node_versions)(default $(default_node))."
