#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
d="$LP_EVENT_DOMAIN"
if [ "$LP_EVENT_KIND" = alias ]; then
  rm -f "$ALIASES/$LP_EVENT_PARENT/$d"
  render "$LP_EVENT_PARENT"
else
  rm -f "$REG/$d" "$SITES/$d.conf"
  rm -rf "$ALIASES/$d"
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
echo "Site removed for $d (its files in /home were kept)"
