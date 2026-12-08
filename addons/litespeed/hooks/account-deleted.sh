#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_EVENT_USERNAME"; n=0
for d in $(domains); do
  [ "$(owner_of "$d")" = "$u" ] || continue
  release "$d"; n=1
done
if [ $n = 1 ]; then rebuild || true; fi
# The account's home may already be gone by now. If it isn't, the holds above kept its website
# folders from being removed when the account itself was deleted: finish that, now that the
# holds are released (rebuild() above let go of them once OpenLiteSpeed restarted without them).
if [ -d "/home/$u" ]; then
  find "/home/$u/sites" -depth -type d -empty -delete 2>/dev/null || true
  rmdir "/home/$u" 2>/dev/null || true
fi
exit 0
