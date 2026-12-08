#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
d="$LP_EVENT_DOMAIN"
if [ "$LP_EVENT_KIND" = alias ]; then
  # Removing an alone alias comes without its parent: find the site it belonged to.
  parent="${LP_EVENT_PARENT:-}"
  if [ -z "$parent" ]; then
    for f in "$ALIASES"/*/"$d"; do [ -e "$f" ] && parent=$(basename "$(dirname "$f")"); done
  fi
  if [ -n "$parent" ]; then
    rm -f "$ALIASES/$parent/$d"
    render "$parent"
  fi
else
  rm -f "$REG/$d" "$SITES/$d.conf"
  rm -rf "$ALIASES/$d"
  forget_root "$d"
fi
# A www.<name> site of its own: <name> stops answering for it, or answers again.
case "$d" in www.*) [ -f "$REG/${d#www.}" ] && render "${d#www.}" ;; esac
# Its redirects, protected folders and error pages go too.
extras_init
for f in "$RD" "$PR" "$EP"; do
  for id in $(awk -F'|' -v d="$d" '$3 == d {print $1}' "$f"); do rm -f "$HTP/$id"; done
  awk -F'|' -v d="$d" '$3 != d' "$f" > "$f.new" && mv -f "$f.new" "$f"; chmod 600 "$f"
done
rm -f "$SNIP/extra/$d.conf"
apply
# Its files go only when asked (the panel's "Also delete the site files").
u="$LP_EVENT_USERNAME"; dir="/home/$u/sites/$d"
if [ "${LP_EVENT_DELETE_FILES:-0}" = 1 ] && [ "$LP_EVENT_KIND" != alias ] && [ -d "$dir" ] && [ ! -L "$dir" ] && id "$u" >/dev/null 2>&1; then
  release_litespeed_hold "$u" "$d"
  runuser -u "$u" -- sh -c 'cd / && rm -rf -- "$1"' sh "$dir"
  # public_html pointed at it: drop the dangling link.
  runuser -u "$u" -- sh -c 'cd / && if [ -L "$1" ] && [ ! -e "$1" ]; then rm -f -- "$1"; fi' sh "/home/$u/public_html" || true
  echo "Site removed for $d, with its files"
else
  echo "Site removed for $d (its files in /home were kept)"
fi
