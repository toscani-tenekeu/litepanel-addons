#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for f in "$APPS"/*/*; do
  [ -f "$f" ] || continue
  [ "$(get "$f" domain)" = "$LP_EVENT_DOMAIN" ] && remove_app "$(basename "$(dirname "$f")")" "$(basename "$f")"
done
exit 0
