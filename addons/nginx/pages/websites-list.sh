#!/bin/bash
# The account's websites: the folder each one serves, single-page mode and a one-word status.
. "$LP_ADDON_DIR/lib.sh"
rows=()
for d in ${LP_DOMAINS:-}; do
  [[ "$d" =~ ^[a-z0-9.-]+$ ]] && owns_site "$LP_USER" "$d" || continue
  r=$(site_root "$LP_USER" "$d"); label=$(root_label "$LP_USER" "$d")
  spa=Off; [ -e "$SPA/$d" ] && spa=On
  custom=no; [ "$label" = public ] || custom=yes
  engine=nginx; [ -f "$SNIP/app/$d.conf" ] && engine=app
  if [ -e "$SUSP/$LP_USER" ]; then st=Suspended
  elif [ -e "$BWBLOCK/$LP_USER" ]; then st=Blocked
  elif [ $engine = app ]; then st=App
  elif [ -d "$r" ]; then st=Ready
  else st=Missing; fi
  rows+=("{\"id\":\"$d\",\"domain\":\"$d\",\"root\":\"$label\",\"spa\":\"$spa\",\"status\":\"$st\",\"custom\":\"$custom\",\"engine\":\"$engine\"}")
done
(IFS=,; echo "[${rows[*]}]")
