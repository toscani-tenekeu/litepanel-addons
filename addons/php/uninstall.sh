#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
for f in "$POOLD"/lp-*.conf; do if [ -e "$f" ]; then rm -f "$f"; fi; done
for u in $(ls "$WORKERS" 2>/dev/null); do for n in $(workers_of "$u"); do remove_worker "$u" "$n"; done; done
rm -f "$SNIP"/*.conf
nginx -t 2>/dev/null && systemctl reload nginx || true
systemctl disable --now "$SVC" 2>/dev/null || true
if [ "$LP_FAMILY" = rhel ]; then
  # Remi's other versions too, and the php<v> / php-fpm<v> links to them.
  for v in $(extra_versions); do
    systemctl disable --now "$(ver_svc "$v")" 2>/dev/null || true
    rm -f -- "$(ver_poold "$v")"/lp-*.conf
  done
  for f in /usr/bin/php[0-9].* /usr/sbin/php-fpm[0-9].*; do if [ -L "$f" ]; then rm -f -- "$f"; fi; done
  dnf remove -y -q php-fpm php-cli php-common 'php[0-9][0-9]-php-*' >/dev/null 2>&1 || true
else apt-get purge -y -qq 'php*-fpm' 'php*-cli' 'php*-common' >/dev/null 2>&1 || true; fi
echo "PHP removed. Sites now serve static files only."
