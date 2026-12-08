#!/bin/bash
. "$LP_ADDON_DIR/pages/_common.sh"
d="${LP_INPUT_DOMAIN:-}"; code="${LP_INPUT_CODE:-}"; page="${LP_INPUT_PAGE:-}"
code=${code%% *}
owns_site "$LP_USER" "$d" || { echo "Pick one of your websites." >&2; exit 1; }
case "$code" in 401|403|404|500|502|503) ;; *) echo "Pick an error code." >&2; exit 1 ;; esac
valid_path "$page" || { echo "Enter the page's path in your site, like /404.html." >&2; exit 1; }
read -r user _ < "$REG/$d"
runuser -u "$user" -- test -f "/home/$user/sites/$d/public$page" || echo "Note: $page doesn't exist in sites/$d/public yet. Create it there."
awk -F'|' -v d="$d" -v c="$code" '$3 == d && $4 == c {f=1} END {exit !f}' "$EP" && { echo "This error already has a page." >&2; exit 1; }
cp -f "$EP" "$EP.bak"
echo "$(new_id)|$LP_USER|$d|$code|$page" >> "$EP"
commit "$EP" "$EP.bak" "$d"
echo "Error $code on $d now shows $page."
