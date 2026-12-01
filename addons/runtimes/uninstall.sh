#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
for d in "$APPS"/*; do
  [ -d "$d" ] || continue
  for n in $(apps_of "$(basename "$d")"); do remove_app "$(basename "$d")" "$n"; done
done
rm -rf -- "${NODE_ROOT:?}" "${RUBY_ROOT:?}"
echo "Apps stopped and removed (their files stay in the accounts' folders)."
