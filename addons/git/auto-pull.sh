#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for f in "$REG"/*__*; do
  [ -f "$f" ] || continue
  [ "$(get "$f" auto)" = 1 ] || continue
  n=$(basename "$f"); u=${n%%__*}; d=${n#*__}
  id "$u" >/dev/null 2>&1 || continue
  pull "$u" "$d" >/dev/null 2>&1 || echo "could not update $u/$d"
done
exit 0
