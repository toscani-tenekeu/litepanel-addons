#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; [ "$LP_ROW_ID" = "$u" ] || { echo "Not yours." >&2; exit 1; }
pass=$(genpass)
rc ACL SETUSER "$u" resetpass ">$pass" >/dev/null
rc ACL SAVE >/dev/null
echo "New password for $u: $pass   (shown only once)"
