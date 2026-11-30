#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
h=$(host)
write_pool
write_nginx
reload_all
# The first request creates SnappyMail's data folders; then set it up.
curl -s -o /dev/null --max-time 30 -H "Host: $h" http://127.0.0.1/ || true
write_snappy_config
if [ "${LP_SETTING_HTTPS:-1}" = "1" ] && [ ! -s "$CERTS/$h/fullchain.pem" ]; then
  if resolves "$h"; then
    if litepanel cert issue --webroot "$ACME" --dir "$CERTS" "$h"; then write_nginx; reload_all; else echo "No certificate yet for $h; use \"Get certificate now\" later."; fi
  else
    echo "$h doesn't point anywhere yet. Webmail works over http until it does; then use \"Get certificate now\"."
  fi
fi
scheme=http; [ -s "$CERTS/$h/fullchain.pem" ] && scheme=https
echo "Webmail: $scheme://$h/ (SnappyMail $(cat "$BASE/version" 2>/dev/null))"
