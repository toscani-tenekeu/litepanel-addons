#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
h=$(host); scheme=http; [ -s "$CERTS/$h/fullchain.pem" ] && scheme=https
how="Your full email address and its password"
# The address only works once its name points to this server.
ips=$(getent ahostsv4 "$h" 2>/dev/null | awk '{print $1}' | sort -u || true)
here=0
for ip in $ips; do case " $(hostname -I 2>/dev/null) " in *" $ip "*) here=1 ;; esac; done
[ "$here" = 1 ] || how="This address does not point to this server yet. Ask your host to add a DNS record for $h."
printf '[{"id":"webmail","url":"%s://%s/","how":"%s","deletable":false}]\n' "$scheme" "$h" "$how"
