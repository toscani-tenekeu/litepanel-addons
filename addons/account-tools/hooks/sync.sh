#!/bin/bash
# account.created / package_changed / features_changed / unsuspended / deleted
u="${LP_EVENT_USERNAME:-}"; [ -n "$u" ] || exit 0
if [ "${LP_EVENT:-}" = account.deleted ]; then exec /usr/local/lib/litepanel/account-path remove "$u"; fi
exec /usr/local/lib/litepanel/account-path sync "$u"
