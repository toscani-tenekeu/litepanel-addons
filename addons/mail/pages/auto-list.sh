#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ensure_files
rows=()
for f in "$AR"/*@*; do
  [ -f "$f" ] || continue
  a=$(basename "$f")
  [ "$(mb_user "$a")" = "$LP_USER" ] || continue
  rows+=("$(python3 -c 'import json,sys; print(json.dumps({"id":sys.argv[1],"address":sys.argv[1],"subject":sys.argv[2],"days":sys.argv[3]}))' "$a" "$(sed -n 's/^subject=//p' "$f" | head -1)" "$(sed -n 's/^days=//p' "$f" | head -1)")")
done
(IFS=,; echo "[${rows[*]}]")
