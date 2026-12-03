#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for f in "$REG"/*__*; do
  [ -f "$f" ] || continue
  [ "$(get "$f" auto)" = 1 ] || continue
  n=$(basename "$f"); u=${n%%__*}; d=${n#*__}
  id "$u" >/dev/null 2>&1 || continue
  # Each one in its own unit: a new commit runs the deploy steps and restarts the apps.
  start_deploy "$u" "$d" auto >/dev/null 2>&1 || true
done
exit 0
