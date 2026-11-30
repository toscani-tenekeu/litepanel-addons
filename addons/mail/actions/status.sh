#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
echo "Mail server name: $(mailhost)"
for s in postfix dovecot opendkim; do echo "$s: $(systemctl is-active $s)"; done
echo "Mailboxes: $(grep -c . "$MB" 2>/dev/null || echo 0)   Forwarders: $(grep -c . "$FW" 2>/dev/null || echo 0)   Domains: $(grep -c . /etc/postfix/litepanel/domains 2>/dev/null || echo 0)"
echo "Listening: $(ss -ltn | awk '{print $4}' | grep -oE ':(25|465|587|993|995)$' | sort -u | tr '\n' ' ')"
