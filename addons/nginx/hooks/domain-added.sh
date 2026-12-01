#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ensure_dirs
d="$LP_EVENT_DOMAIN"; u="$LP_EVENT_USERNAME"
if [ "$LP_EVENT_KIND" = alias ]; then
  install -d -m 700 "$ALIASES/$LP_EVENT_PARENT"; : > "$ALIASES/$LP_EVENT_PARENT/$d"
  render "$LP_EVENT_PARENT"
else
  echo "$u $LP_EVENT_KIND" > "$REG/$d"
  make_site_dir "$d" "$u" "$LP_EVENT_KIND"
  render "$d"
fi
# A www.<name> site of its own: <name> stops answering for it, or answers again.
case "$d" in www.*) [ -f "$REG/${d#www.}" ] && render "${d#www.}" ;; esac
if ! apply; then
  # Never leave nginx broken: undo this change.
  if [ "$LP_EVENT_KIND" = alias ]; then rm -f "$ALIASES/$LP_EVENT_PARENT/$d"; render "$LP_EVENT_PARENT"; else rm -f "$REG/$d" "$SITES/$d.conf"; fi
  apply || true
  exit 1
fi
echo "Site ready for $d"
