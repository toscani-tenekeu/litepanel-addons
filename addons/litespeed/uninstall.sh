#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
# Every site goes back to nginx.
for d in $(domains); do
  release "$d"
  if [ -f "$NGINX_DATA/sites/$d" ]; then nginx_render "$d" >/dev/null 2>&1 || true; fi
done
systemctl disable --now lshttpd >/dev/null 2>&1 || true
# Every hold this addon ever made: none of these website folders are served by LiteSpeed any more.
"$PINS" keep || true
rm -rf /etc/systemd/system/lshttpd.service.d
if [ "$LP_FAMILY" = rhel ] && grep -q 'lshttpd' /etc/systemd/system/lshttpd.service 2>/dev/null; then rm -f /etc/systemd/system/lshttpd.service; fi
systemctl daemon-reload
pkill -x litespeed 2>/dev/null || true
if [ "$LP_FAMILY" = rhel ]; then
  dnf remove -y -q openlitespeed 'lsphp*' >/dev/null 2>&1 || true
  rm -f /etc/yum.repos.d/litespeed.repo
else
  DEBIAN_FRONTEND=noninteractive apt-get purge -y -qq openlitespeed 'lsphp*' >/dev/null 2>&1 || true
  rm -f /etc/apt/sources.list.d/litespeed.list /usr/share/keyrings/litespeed.gpg
fi
rm -rf -- "${LS:?}"
echo "OpenLiteSpeed removed; every site is served by nginx again."
