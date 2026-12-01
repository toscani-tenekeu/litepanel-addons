#!/bin/bash
. "$LP_ADDON_DIR/pages/_common.sh"
d="${LP_INPUT_DOMAIN:-}"; path="${LP_INPUT_PATH:-}"; login="${LP_INPUT_LOGIN:-}"; pass="${LP_INPUT_PASSWORD:-}"
owns_site "$LP_USER" "$d" || { echo "Pick one of your websites." >&2; exit 1; }
valid_path "$path" && [ "$path" != "/" ] || { echo "Enter a folder of the site, like /admin or /private." >&2; exit 1; }
[[ "$login" =~ ^[A-Za-z0-9._-]{1,40}$ ]] || { echo "Use letters, digits, . _ and - for the user name." >&2; exit 1; }
[ ${#pass} -ge 8 ] && [ ${#pass} -le 100 ] || { echo "Use a password of 8 to 100 characters." >&2; exit 1; }
awk -F'|' -v d="$d" -v p="$path" '$3 == d && $4 == p {f=1} END {exit !f}' "$PR" && { echo "This folder is already protected." >&2; exit 1; }
id=$(new_id)
printf '%s:%s\n' "$login" "$(printf '%s' "$pass" | openssl passwd -apr1 -stdin)" > "$HTP/$id"
chown "root:$(web_user)" "$HTP/$id"; chmod 640 "$HTP/$id"
cp -f "$PR" "$PR.bak"
echo "$id|$LP_USER|$d|$path|$login" >> "$PR"
commit "$PR" "$PR.bak" "$d"
echo "$d$path now asks for a user name and password ($login)."
