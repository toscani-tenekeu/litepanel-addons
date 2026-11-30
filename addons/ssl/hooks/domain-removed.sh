#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
if [ "$LP_EVENT_KIND" != alias ]; then
  rm -f "$SNIP/$LP_EVENT_DOMAIN.conf"; rm -rf "$CERTS/$LP_EVENT_DOMAIN"
  reload_nginx
fi
