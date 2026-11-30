#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
[ "${LP_SETTING_AUTO_ISSUE:-1}" = "1" ] || exit 0
d="$LP_EVENT_DOMAIN"
# The alias joins its domain's certificate.
[ "$LP_EVENT_KIND" = alias ] && d="$LP_EVENT_PARENT"
# A brand-new name can take a moment to answer everywhere: try again before giving up.
# The hourly timer also gets any certificate still missing.
issue "$d" || { sleep 20; issue "$d"; } || { sleep 40; issue "$d"; }
