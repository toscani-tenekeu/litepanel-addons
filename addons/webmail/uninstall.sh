#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
rm -f -- "$CONF" "$POOLD/lp-webmail.conf"
reload_all || true
echo "Webmail removed from nginx and PHP. Its files in $BASE were kept."
