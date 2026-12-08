#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_EVENT_USERNAME"; n=0
for d in $(domains); do
  [ "$(owner_of "$d")" = "$u" ] || continue
  release "$d"; n=1
done
# userdel runs before this hook and stops at the folders still held, leaving part of the home
# behind (a new account could get the same uid and own it): let the holds go, then remove the rest.
if [ $n = 1 ]; then
  rebuild || true
  release_pins || true
  if [[ "$u" =~ ^[a-z][a-z0-9_-]*$ ]] && ! id "$u" >/dev/null 2>&1 && [ -d "/home/$u" ] && [ ! -L "/home/$u" ]; then
    rm -rf --one-file-system -- "/home/${u:?}" || true
  fi
fi
exit 0
