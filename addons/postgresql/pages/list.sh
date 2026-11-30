#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
e=$(engine)
p=$(printf '%s' "$LP_USER" | sed 's/_/\\_/g')
rows=$(sql "SELECT datname, pg_database_size(datname) FROM pg_database WHERE datname LIKE '${p}\\_%' ORDER BY 1" | tr '|' '\t')
out="["; first=1
while IFS=$'\t' read -r name size; do
  [ -n "${name:-}" ] || continue
  own "$name" || continue
  if [ "$size" -ge 1048576 ]; then hs="$((size / 1048576)) MB"; elif [ "$size" -ge 1024 ]; then hs="$((size / 1024)) KB"; else hs="$size B"; fi
  [ $first = 1 ] || out="$out,"; first=0
  out="$out{\"id\":\"$name\",\"name\":\"$name\",\"user\":\"$name\",\"size\":\"$hs\",\"engine\":\"$e\"}"
done <<< "$rows"
echo "$out]"
