#!/bin/bash
# The panel got a new certificate: FTP uses it too.
. "$LP_ADDON_DIR/lib.sh"
write_pem
systemctl restart "$(svc)" 2>/dev/null || true
