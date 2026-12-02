#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
install -d -m 700 "$REG"
if [ ! -x "$LS/bin/lswsctrl" ]; then
  add_repo
  pkg_install openlitespeed
fi
# The package starts the server with its own settings (port 80 and 7080 on every address): put ours in at once.
systemctl stop lshttpd >/dev/null 2>&1 || true
ensure_lsphp "$(default_php)" || echo "PHP $(default_php) for LiteSpeed could not be installed now; it is tried again when a site needs it."
rebuild
echo "OpenLiteSpeed is running on 127.0.0.1:$(port) behind nginx. Sites stay on nginx until an account picks LiteSpeed for them."
