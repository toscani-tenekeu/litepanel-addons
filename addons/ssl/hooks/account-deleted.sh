#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for d in ${LP_EVENT_DOMAINS:-}; do rm -f "$SNIP/$d.conf" "${NOAUTO:?}/$d" "${REDIR:?}/$d"; rm -rf "${CERTS:?}/${d:?}"; done
reload_nginx
