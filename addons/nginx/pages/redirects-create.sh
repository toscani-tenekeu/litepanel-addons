#!/bin/bash
. "$LP_ADDON_DIR/pages/_common.sh"
d="${LP_INPUT_DOMAIN:-}"; path="${LP_INPUT_PATH:-}"; target="${LP_INPUT_TARGET:-}"
code=301; [ "${LP_INPUT_KIND:-}" = "Temporary (302)" ] && code=302
owns_site "$LP_USER" "$d" || { echo "Pick one of your websites." >&2; exit 1; }
[ -z "$path" ] && path="*"
[ "$path" = "*" ] || valid_path "$path" || { echo "The path starts with / and uses letters, digits, . _ ~ / and - (for example /old-page)." >&2; exit 1; }
valid_target "$target" || { echo "Send it to a full address starting with https:// or http://." >&2; exit 1; }
awk -F'|' -v d="$d" -v p="$path" '$3 == d && $4 == p {f=1} END {exit !f}' "$RD" && { echo "This path already redirects." >&2; exit 1; }
cp -f "$RD" "$RD.bak"
echo "$(new_id)|$LP_USER|$d|$path|$target|$code" >> "$RD"
commit "$RD" "$RD.bak" "$d"
if [ "$path" = "*" ]; then echo "All of $d now redirects to $target ($code)."; else echo "$d$path now redirects to $target ($code)."; fi
