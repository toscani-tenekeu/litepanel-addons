#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
[ "${LP_SETTING_AUTO_ISSUE:-1}" = "1" ] || exit 0
if [ "$LP_EVENT_KIND" = alias ]; then
  # The alias joins its domain's certificate.
  issue "$LP_EVENT_PARENT"
else
  issue "$LP_EVENT_DOMAIN"
fi
