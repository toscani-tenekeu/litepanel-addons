#!/bin/bash
# Prints the facts of one certificate.
. "$LP_ADDON_DIR/lib.sh"
d="$LP_ROW_ID"
own_site "$d" || exit 1
cert_facts "$d" full
[ "$C_STATE" != none ] || { echo "$d has no certificate." >&2; exit 1; }
echo "Certificate for $d"
echo "Status: $C_STATUS"
echo "Issuer: $C_ISSUER"
echo "Valid from: $C_START"
echo "Valid until: $C_END"
if [ "$C_LEFT" -lt 0 ]; then echo "Expired $(( -C_LEFT )) day(s) ago"; else echo "Days left: $C_LEFT"; fi
echo "Covers: $C_SANS"
echo "Key type: $C_KEY"
if [ "$C_STATE" = custom ]; then
  echo "Auto-renew: no, this is a certificate you uploaded"
elif [ "$(cat "$CERTS/$d/staging" 2>/dev/null)" = 1 ]; then
  echo "Auto-renew: yes (Let's Encrypt test certificate)"
else
  echo "Auto-renew: yes, about 30 days before it expires"
fi
if redirect_on "$d"; then echo "HTTPS redirect: on"; else echo "HTTPS redirect: off"; fi
