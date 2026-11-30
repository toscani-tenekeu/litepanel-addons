#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
h=$(host); scheme=http; [ -s "$CERTS/$h/fullchain.pem" ] && scheme=https
printf '[{"id":"webmail","url":"%s://%s/","how":"Your full email address and its password","deletable":false}]\n' "$scheme" "$h"
