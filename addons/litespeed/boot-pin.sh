#!/bin/bash
# Run by systemd (ExecStartPre on lshttpd.service) before OpenLiteSpeed starts: re-makes every
# hold, since the bind mounts pins.py made do not survive a reboot.
. "$LP_ADDON_DIR/lib.sh"
pin_all
exit 0
