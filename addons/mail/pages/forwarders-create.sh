#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ensure_files
d="$LP_INPUT_DOMAIN"; addr="$LP_INPUT_NAME@$d"
owned_domain "$d" || { echo "That domain is not yours." >&2; exit 1; }
valid_addr "$addr" || { echo "Use letters, digits, dots, - and _ for the name." >&2; exit 1; }
grep -q "^$addr|" "$MB" && { echo "$addr is an email account already." >&2; exit 1; }
grep -q "^$addr|" "$FW" && { echo "$addr is already forwarded. Delete it first." >&2; exit 1; }
max=$(num "${LP_LIMIT_FORWARDERS:-}" 0)
if [ "$max" -gt 0 ] && [ "$(awk -F'|' -v u="$LP_USER" '$2==u' "$FW" | wc -l)" -ge "$max" ]; then echo "Your package allows $max forwarders." >&2; exit 1; fi
dests=""
IFS=', ' read -ra list <<< "$LP_INPUT_TO"
for x in "${list[@]}"; do
  [ -n "$x" ] || continue
  x=$(printf '%s' "$x" | tr 'A-Z' 'a-z')
  valid_addr "$x" || { echo "\"$x\" is not an email address." >&2; exit 1; }
  dests="${dests:+$dests,}$x"
done
[ -n "$dests" ] || { echo "Add at least one address to forward to." >&2; exit 1; }
echo "$addr|$LP_USER|$dests" >> "$FW"
regen
echo "Mail for $addr now goes to ${dests//,/, }."
