#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
rm -f "$CONF" "$POOLD/lp-pma.conf"
reload_all || true
rm -rf "$BASE"
userdel "$PUSER" 2>/dev/null || true
echo "phpMyAdmin removed."
