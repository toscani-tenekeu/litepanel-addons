#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
d="$LP_ROW_ID"
own_site "$d" || exit 1
[ -s "$CERTS/$d/fullchain.pem" ] || { echo "$d has no certificate." >&2; exit 1; }
install -d -m 700 "$REDIR"; echo on > "$REDIR/$d"
write_snippet "$d"; reload_nginx
echo "HTTP now goes to HTTPS on $d."
