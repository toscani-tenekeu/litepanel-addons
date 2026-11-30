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
apply
echo "Site removed for $d (its files in /home were kept)"
