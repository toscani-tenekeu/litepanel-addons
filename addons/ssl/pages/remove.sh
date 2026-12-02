#!/bin/bash
# Removes a website's certificate: the site goes back to HTTP only and no new one is fetched by itself.
. "$LP_ADDON_DIR/lib.sh"
d="$LP_ROW_ID"
own_site "$d" || exit 1
if is_panel_host "$d"; then echo "$d is this server's own name and its certificate also protects the panel. It cannot be removed here." >&2; exit 1; fi
[ -d "$CERTS/$d" ] || { echo "$d has no certificate." >&2; exit 1; }
rm -rf "${CERTS:?}/${d:?}"
rm -f "${SNIP:?}/${d:?}.conf" "${REDIR:?}/${d:?}"
install -d -m 700 "$NOAUTO"; : > "$NOAUTO/$d"
reload_nginx
echo "The certificate of $d is removed. The site now answers on HTTP only."
