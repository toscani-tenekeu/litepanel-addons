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
apply
echo "Site removed for $d (its files in /home were kept)"
