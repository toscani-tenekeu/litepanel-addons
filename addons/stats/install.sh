#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
command -v python3 >/dev/null || { if [ "$LP_FAMILY" = rhel ]; then dnf install -y -q python3; else apt-get install -y -qq python3 >/dev/null; fi; }
install -d -m 700 "$LP_DATA_DIR" "$CACHE"
echo "Visitor statistics are ready. Accounts see them under Visitors; the full report installs GoAccess the first time it is asked for."
