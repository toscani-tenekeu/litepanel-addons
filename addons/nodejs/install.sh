#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
install -d -m 755 /opt/litepanel "$NODE_ROOT"
install -d -m 700 "$APPS"
# Only the default version now; the others install the first time an app picks them.
install_node "$(default_node)"
adopt_old_apps
sync_path
echo "Node.js offered: $(node_versions)(default $(default_node))."
