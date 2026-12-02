#!/bin/bash
# The account's websites and the engine each one uses.
. "$LP_ADDON_DIR/lib.sh"
out="["; first=1
for d in ${LP_DOMAINS:-}; do
  [ -f "$NGINX_DATA/sites/$d" ] || continue
  engine=nginx; php=""
  if [ -f "$REG/$d" ]; then
    # A Node.js, Python or Ruby app can have taken the site over since.
    if ours "$d"; then engine=LiteSpeed; php="PHP $(php_for "$d" "$LP_USER")"; else rm -f -- "${REG:?}/${d:?}"; fi
  fi
  [ $first = 1 ] || out="$out,"; first=0
  out="$out{\"id\":\"$d\",\"domain\":\"$d\",\"engine\":\"$engine\",\"php\":\"$php\"}"
done
echo "$out]"
