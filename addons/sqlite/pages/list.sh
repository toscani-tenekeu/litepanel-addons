#!/bin/bash
# SQLite files anywhere in the account's home (by name), largest search capped.
. "$LP_ADDON_DIR/lib.sh"
home="/home/$LP_USER"; e=$(engine)
out="["; first=1
while IFS= read -r f; do
  as_user head -c 16 "$f" 2>/dev/null | grep -q '^SQLite format 3' || continue
  rel=${f#$home/}
  size=$(as_user stat -c %s "$f" 2>/dev/null) || continue; if [ "$size" -ge 1048576 ]; then hs="$((size / 1048576)) MB"; elif [ "$size" -ge 1024 ]; then hs="$((size / 1024)) KB"; else hs="$size B"; fi
  tables=$(as_user sqlite3 -readonly "$f" "SELECT count(*) FROM sqlite_master WHERE type='table'" 2>/dev/null || echo "?")
  j=$(python3 -c 'import json,sys; print(json.dumps(sys.argv[1]))' "$rel")
  [ $first = 1 ] || out="$out,"; first=0
  out="$out{\"id\":$j,\"path\":$j,\"size\":\"$hs\",\"tables\":\"$tables\",\"engine\":\"$e\"}"
done < <(as_user find "$home" -maxdepth 6 -type f \( -name '*.sqlite' -o -name '*.sqlite3' -o -name '*.db' \) -size -20G 2>/dev/null | head -200)
echo "$out]"
