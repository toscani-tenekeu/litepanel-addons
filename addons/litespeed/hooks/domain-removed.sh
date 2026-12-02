#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
d="$LP_EVENT_DOMAIN"
if [ "${LP_EVENT_KIND:-}" = alias ]; then
  # An alias removed on its own comes without its parent: redraw when any site is on LiteSpeed.
  if [ -n "$(domains)" ]; then rebuild || true; fi
  exit 0
fi
[ -f "$REG/$d" ] || exit 0
release "$d"
rebuild || true
exit 0
