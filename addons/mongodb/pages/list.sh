#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
e=$(engine)
sizes=$(mjs "db0.adminCommand({ listDatabases: 1 }).databases.forEach(d => print(d.name + ' ' + d.sizeOnDisk))")
out="["; first=1
for name in $(dbs_of "$LP_USER"); do
  own "$name" || continue
  size=$(echo "$sizes" | awk -v n="$name" '$1 == n {print $2}'); size=${size:-0}
  if [ "$size" -ge 1048576 ]; then hs="$((size / 1048576)) MB"; elif [ "$size" -ge 1024 ]; then hs="$((size / 1024)) KB"; else hs="$size B"; fi
  [ $first = 1 ] || out="$out,"; first=0
  out="$out{\"id\":\"$name\",\"name\":\"$name\",\"user\":\"$name\",\"size\":\"$hs\",\"engine\":\"$e\"}"
done
echo "$out]"
