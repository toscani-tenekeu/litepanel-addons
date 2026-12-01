#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
systemctl disable --now "$(svc)" >/dev/null 2>&1 || true
rm -f "$PASSWD" "$PDB" "$PEM"
if [ "$LP_FAMILY" = rhel ]; then dnf remove -y -q pure-ftpd >/dev/null 2>&1 || true
else DEBIAN_FRONTEND=noninteractive apt-get purge -y -qq pure-ftpd pure-ftpd-common >/dev/null 2>&1 || true; fi
echo "FTP removed. Account files are untouched."
