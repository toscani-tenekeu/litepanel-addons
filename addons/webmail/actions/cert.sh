#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
h=$(host)
resolves "$h" || { echo "$h doesn't point anywhere yet." >&2; exit 1; }
litepanel cert issue --webroot "$ACME" --dir "$CERTS" "$h"
write_nginx; reload_all
echo "https://$h/ is ready."
