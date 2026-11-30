#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
for f in "$POOLD"/lp-*.conf; do if [ -e "$f" ]; then rm -f "$f"; fi; done
rm -f "$SNIP"/*.conf
nginx -t 2>/dev/null && systemctl reload nginx || true
systemctl disable --now "$SVC" 2>/dev/null || true
if [ "$LP_FAMILY" = rhel ]; then dnf remove -y -q php-fpm php-cli php-common || true; else apt-get purge -y -qq 'php*-fpm' 'php*-cli' 'php*-common' >/dev/null 2>&1 || true; fi
echo "PHP removed. Sites now serve static files only."
