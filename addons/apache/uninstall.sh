#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
# Every domain goes back to nginx first.
if [ -f "$DOMAINS" ]; then
  for d in $(awk '{print $1}' "$DOMAINS"); do release "$d" || true; done
fi
# Snippets of ours that are left (a domain missing from the list).
for f in "$SNIPAPP"/*.conf; do
  [ -f "$f" ] || continue
  if [ "$(head -1 "$f")" = "$MARK" ]; then d=$(basename "$f" .conf); rm -f -- "${f:?}"; nginx_render "$d" || true; fi
done
systemctl disable --now "$SVC" 2>/dev/null || true
rm -rf -- "${CONF:?}"
rm -f -- "${MAIN:?}"
if [ "$LP_FAMILY" = rhel ]; then
  dnf remove -y -q httpd >/dev/null 2>&1 || true
else
  a2disconf -q litepanel >/dev/null 2>&1 || true
  apt-get -o DPkg::Lock::Timeout=300 purge -y -qq apache2 apache2-bin apache2-data apache2-utils >/dev/null 2>&1 || echo "Apache is stopped and unused, but its packages could not be removed now (apt was busy). Remove them later with: apt purge apache2" >&2
fi
for f in "$LOGD"/lp-*.log; do [ -f "$f" ] && rm -f -- "${f:?}"; done
nginx -t >/dev/null 2>&1 && systemctl reload nginx || true
echo "Apache removed. Every domain is back on nginx."
