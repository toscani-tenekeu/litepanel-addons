#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
install -d -m 700 "$REG"
if [ ! -x "$LS/bin/lswsctrl" ]; then
  add_repo
  pkg_install openlitespeed
fi
# The RPM only ships an init script (lsws): use the package's own systemd unit, under the name the addon manages.
if [ "$LP_FAMILY" = rhel ] && [ ! -f /etc/systemd/system/lshttpd.service ] && [ -f "$LS/admin/misc/lshttpd.service" ]; then
  systemctl stop lsws >/dev/null 2>&1 || true
  chkconfig lsws off >/dev/null 2>&1 || true
  install -m 644 "$LS/admin/misc/lshttpd.service" /etc/systemd/system/lshttpd.service
  systemctl daemon-reload
fi
# The package starts the server with its own settings (port 80 and 7080 on every address): put ours in at once.
systemctl stop lshttpd >/dev/null 2>&1 || true
ensure_lsphp "$(default_php)" || echo "PHP $(default_php) for LiteSpeed could not be installed now; it is tried again when a site needs it."
# The holds (bind mounts) do not survive a reboot: re-make them before OpenLiteSpeed starts.
install -d -m 755 /etc/systemd/system/lshttpd.service.d
cat > /etc/systemd/system/lshttpd.service.d/litepanel-pins.conf <<EOF
$MARK
[Service]
ExecStartPre=/usr/bin/env LP_ADDON_DIR=$LP_ADDON_DIR LP_DATA_DIR=$LP_DATA_DIR /bin/bash $LP_ADDON_DIR/boot-pin.sh
EOF
systemctl daemon-reload
rebuild
echo "OpenLiteSpeed is running on 127.0.0.1:$(port) behind nginx. Sites stay on nginx until an account picks LiteSpeed for them."
