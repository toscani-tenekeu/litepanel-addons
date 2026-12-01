#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
wanted files || exit 0
f="$dir/files/home.tar"
[ -f "$f" ] || { echo "files: not in this backup"; exit 0; }
id "$u" >/dev/null 2>&1 || { echo "The account $u does not exist" >&2; exit 1; }
member=("$u")
if [ -n "$sel" ]; then
  sel="${sel#/}"; sel="${sel%/}"
  [[ "$sel" =~ ^[A-Za-z0-9._/@\ -]{1,500}$ ]] && [[ "/$sel/" != *"/../"* ]] || { echo "Invalid folder" >&2; exit 1; }
  member=("$u/$sel")
fi
# Unpacked by the account's own user: a link the account planted can't
# make the restore write anywhere it couldn't write itself.
runuser -u "$u" -- tar -xf - -C /home --no-same-owner --overwrite "${member[@]}" < "$f"
echo "files: restored${sel:+ ($sel)}"
