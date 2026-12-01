#!/bin/bash
. "$LP_ADDON_DIR/pages/_common.sh"
rows=()
while IFS='|' read -r id u d path target code; do
  rows+=("$(python3 -c 'import json,sys; print(json.dumps(dict(zip(["id","domain","path","target","code"], sys.argv[1:]))))' "$id" "$d" "$( [ "$path" = "*" ] && echo "(whole site)" || echo "$path")" "$target" "$code")")
done < <(rows_of "$RD")
(IFS=,; echo "[${rows[*]}]")
