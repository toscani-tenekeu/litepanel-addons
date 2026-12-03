#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
install -d -m 755 /opt/litepanel "$PY_ROOT"
install -d -m 700 "$APPS"
# SELinux (AlmaLinux, Rocky): nginx may connect to the apps' local ports.
if command -v selinuxenabled >/dev/null 2>&1 && selinuxenabled; then setsebool -P httpd_can_network_connect 1 2>/dev/null || true; fi
if [ "$LP_FAMILY" = rhel ]; then
  dnf install -y -q python3 python3-pip >/dev/null
else
  apt-get update -qq
  apt-get install -y -qq python3 python3-venv python3-pip >/dev/null
fi
install_python "$(default_py)" || echo "Python $(default_py) could not be installed now; it is tried again when an app needs it."
adopt_old_apps
sync_path
echo "Python offered: $(py_versions)(default $(default_py))."
