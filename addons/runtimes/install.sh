#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
install -d -m 755 /opt/litepanel "$NODE_ROOT"
install -d -m 700 "$APPS"
for m in $(node_versions); do install_node "$m"; done
if [ "$LP_FAMILY" = rhel ]; then
  dnf install -y -q python3 python3-pip
else
  apt-get update -qq
  apt-get install -y -qq python3 python3-venv python3-pip >/dev/null
fi
echo "Python $(python3 --version | cut -d' ' -f2) ready."
echo "Node.js versions: $(for m in $(node_versions); do "$NODE_ROOT/$m/bin/node" --version; done | tr '\n' ' ')"
