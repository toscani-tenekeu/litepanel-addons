#!/bin/bash
# All mail to addresses that don't exist on a domain goes to one address.
. "$LP_ADDON_DIR/lib.sh"
ensure_files
d="${LP_INPUT_DOMAIN:-}"; dest=$(printf '%s' "${LP_INPUT_DESTINATION:-}" | tr 'A-Z' 'a-z' | tr -d ' ')
owned_domain "$d" || { echo "Pick one of your domains." >&2; exit 1; }
valid_addr "$dest" || { echo "Enter one email address to send it to." >&2; exit 1; }
[ "${dest#*@}" != "$d" ] || mb_get "$dest" | grep -q . || { echo "$dest doesn't exist. Create that mailbox first, or use another address." >&2; exit 1; }
grep -q "^$d|" "$CA" && { echo "$d already has a catch-all. Delete it first." >&2; exit 1; }
echo "$d|$LP_USER|$dest" >> "$CA"
regen
echo "Mail to any other address @$d now goes to $dest."
