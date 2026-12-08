#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
rel="$LP_ROW_ID"
[[ "$rel" != *".."* ]] && [[ "$rel" != /* ]] || { echo "Invalid path." >&2; exit 1; }
f="/home/$LP_USER/$rel"
as_user test -f "$f" && as_user head -c 16 "$f" | grep -q '^SQLite format 3' || { echo "Not an SQLite database." >&2; exit 1; }
as_user rm -f -- "$f" "$f-wal" "$f-shm"
echo "Deleted $rel."
