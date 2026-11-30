#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
litepanel cert renew --webroot "$ACME" --dir "$CERTS"
reload_nginx
echo "Done."
