#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
if [ "$LP_FAMILY" = rhel ]; then
  dnf install -y -q epel-release >/dev/null 2>&1 || true
  dnf install -y -q pure-ftpd openssl
else
  apt-get update -qq
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq pure-ftpd openssl >/dev/null
fi
configure
echo "FTP is ready on port 21 (TLS accepted). Passive ports: ${LP_SETTING_PASSIVE_FROM:-30000}-${LP_SETTING_PASSIVE_TO:-30099}. Open 21 and that range on the Firewall page."
