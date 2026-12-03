#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
for f in "$POOLD"/lp-*.conf; do if [ -e "$f" ]; then rm -f "$f"; fi; done
for u in $(ls "$WORKERS" 2>/dev/null); do for n in $(workers_of "$u"); do remove_worker "$u" "$n"; done; done
rm -f "$SNIP"/*.conf
nginx -t 2>/dev/null && systemctl reload nginx || true
systemctl disable --now "$SVC" 2>/dev/null || true
if [ "$LP_FAMILY" = rhel ]; then dnf remove -y -q php-fpm php-cli php-common || true; else apt-get purge -y -qq 'php*-fpm' 'php*-cli' 'php*-common' >/dev/null 2>&1 || true; fi
echo "PHP removed. Sites now serve static files only."
