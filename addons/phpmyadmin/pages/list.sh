#!/bin/bash
# The account's MariaDB databases, each with a one-click "Open in phpMyAdmin".
. "$LP_ADDON_DIR/lib.sh"
h=$(host); scheme=http; [ -n "$(tls_files)" ] && scheme=https
url="$scheme://$h/phpmyadmin/"
p=$(printf '%s' "$LP_USER" | sed 's/_/\\_/g')
rows=$(mariadb --protocol=socket -uroot -N -B -e "SELECT s.SCHEMA_NAME, COALESCE(SUM(t.DATA_LENGTH + t.INDEX_LENGTH), 0), COUNT(t.TABLE_NAME), MAX(COALESCE(t.UPDATE_TIME, t.CREATE_TIME))
  FROM information_schema.SCHEMATA s LEFT JOIN information_schema.TABLES t ON t.TABLE_SCHEMA = s.SCHEMA_NAME
  WHERE s.SCHEMA_NAME LIKE '${p}\\_%' GROUP BY s.SCHEMA_NAME ORDER BY s.SCHEMA_NAME" 2>/dev/null || true)
out="["; first=1
while IFS=$'\t' read -r name size tables changed; do
  [[ "${name:-}" =~ ^${LP_USER}_[a-z0-9_]{1,32}$ ]] || continue
  if [ "$size" -ge 1048576 ]; then hs="$((size / 1048576)) MB"; elif [ "$size" -ge 1024 ]; then hs="$((size / 1024)) KB"; else hs="$size B"; fi
  [ "$changed" = NULL ] && changed="-"
  [ $first = 1 ] || out="$out,"; first=0
  out="$out{\"id\":\"$name\",\"name\":\"$name\",\"size\":\"$hs\",\"tables\":$tables,\"changed\":\"${changed%:*}\",\"url\":\"$url\",\"deletable\":false}"
done <<< "$rows"
echo "$out]"
