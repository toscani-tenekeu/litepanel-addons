#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
p=$(printf '%s' "$LP_USER" | sed 's/_/\\_/g')
rows=$(sql "SELECT s.SCHEMA_NAME, COALESCE(SUM(t.DATA_LENGTH + t.INDEX_LENGTH), 0), COUNT(t.TABLE_NAME)
  FROM information_schema.SCHEMATA s LEFT JOIN information_schema.TABLES t ON t.TABLE_SCHEMA = s.SCHEMA_NAME
  WHERE s.SCHEMA_NAME LIKE '${p}\\_%' GROUP BY s.SCHEMA_NAME ORDER BY s.SCHEMA_NAME")
# Which database server this is, so accounts know what their apps talk to.
engine="MariaDB $(mariadb --version 2>/dev/null | grep -o '[0-9]*\.[0-9]*\.[0-9]*-MariaDB' | head -1 | sed 's/-MariaDB//' || true)"
out="["; first=1
while IFS=$'\t' read -r name size tables; do
  [ -n "${name:-}" ] || continue
  own "$name" || continue
  if [ "$size" -ge 1048576 ]; then hs="$((size / 1048576)) MB"; elif [ "$size" -ge 1024 ]; then hs="$((size / 1024)) KB"; else hs="$size B"; fi
  [ $first = 1 ] || out="$out,"; first=0
  out="$out{\"id\":\"$name\",\"name\":\"$name\",\"user\":\"$name\",\"size\":\"$hs\",\"tables\":$tables,\"engine\":\"$engine\"}"
done <<< "$rows"
echo "$out]"
