#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ensure_files
a="$LP_ROW_ID"
[ "$(mb_user "$a")" = "$LP_USER" ] && [ -f "$AR/$a" ] || { echo "Not found." >&2; exit 1; }
rm -f "$AR/$a"
write_sieve "$a"
echo "The automatic reply of $a is off."
