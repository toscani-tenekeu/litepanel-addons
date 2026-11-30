#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
systemctl disable --now pdns 2>/dev/null || true
d=$(conf_dir)
if [ -f "$d/pdns.conf.orig" ]; then mv -f "$d/pdns.conf.orig" "$d/pdns.conf"; fi
for f in "$d"/pdns.d/*.litepanel-off; do if [ -e "$f" ]; then mv "$f" "${f%.litepanel-off}"; fi; done
if [ "$LP_FAMILY" = rhel ]; then dnf remove -y -q pdns pdns-backend-sqlite || true; else apt-get remove -y -qq pdns-server pdns-backend-sqlite3 >/dev/null || true; fi
echo "PowerDNS removed. The zone database in $DBDIR was kept."
