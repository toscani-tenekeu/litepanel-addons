#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ensure_files
d="$LP_ROW_ID"
grep -q "^$d|$LP_USER|" "$CA" || { echo "Not found." >&2; exit 1; }
awk -F'|' -v d="$d" '$1 != d' "$CA" > "$CA.new" && mv -f "$CA.new" "$CA"; chmod 600 "$CA"
regen
echo "Mail to unknown addresses @$d is refused again."
