#!/bin/bash
# Writes the PHP pool and the nginx site, and gets a certificate when needed. Safe to run again.
. "$LP_ADDON_DIR/lib.sh"
detect
h=$(host)
write_pool
write_nginx
reload_all
if [ -z "$(tls_files)" ] && resolves "$h"; then
  install -d -m 755 "$ACME"
  if litepanel cert issue --webroot "$ACME" --dir "$CERTS" "$h"; then write_nginx; reload_all; fi
fi
scheme=http; [ -n "$(tls_files)" ] && scheme=https
echo "phpMyAdmin $(cat "$BASE/version" 2>/dev/null) is ready at $scheme://$h/phpmyadmin/"
