#!/bin/bash
# account.created / features_changed / package_changed / suspended / unsuspended / deleted
. "$LP_ADDON_DIR/lib.sh"
u="${LP_EVENT_USERNAME:-}"; valid_user "$u" || exit 0
case "${LP_EVENT:-}" in
  account.deleted) remove_member "$u" ;;
  account.features_changed)
    if [ -n "${LP_EVENT_OFF+x}" ]; then
      st=$(litepanel accounts --features | awk -v u="$u" '$1 == u {print $2; exit}')
      sync_user "$u" "${st:-active}" "$LP_EVENT_OFF"
    else
      sync_one "$u"
    fi ;;
  *) sync_one "$u" ;;
esac
