#!/bin/bash
# The domain's Apache choice goes with it.
. "$LP_ADDON_DIR/lib.sh"
d="${LP_EVENT_DOMAIN:?}"
registered "$d" || [ "$(snippet_owner "$d")" = apache ] || exit 0
drop_files "$d"; forget "$d"
apache_reload || true
nginx -t >/dev/null 2>&1 && systemctl reload nginx || true
exit 0
