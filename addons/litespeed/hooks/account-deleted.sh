#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_EVENT_USERNAME"; n=0
for d in $(domains); do
  [ "$(owner_of "$d")" = "$u" ] || continue
  release "$d"; n=1
done
if [ $n = 1 ]; then rebuild || true; fi
exit 0
