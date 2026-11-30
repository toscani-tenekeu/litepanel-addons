#!/bin/bash
# Tools the app installers use to unpack downloads.
. "$LP_ADDON_DIR/lib.sh"
if [ "$LP_FAMILY" = rhel ]; then dnf install -y -q unzip bzip2 tar; else apt-get install -y -qq unzip bzip2 >/dev/null; fi
install -d -m 700 "$REG" "$CACHE"
echo "One-click apps: $APPS_LIST"
