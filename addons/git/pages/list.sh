#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
rows=()
for f in "$REG/${LP_USER}__"*; do
  [ -f "$f" ] || continue
  d=$(get "$f" domain)
  c=$(git_as "$LP_USER" "/home/$LP_USER/sites/$d/public" log -1 --format='%h %s' 2>/dev/null | head -c 80 || true)
  a="By hand"; [ "$(get "$f" auto)" = 1 ] && a="Every 10 minutes"
  rows+=("$(python3 -c 'import json,sys; print(json.dumps(dict(zip(["id","domain","url","branch","commit","auto","auto_on"], sys.argv[1:]))))' "$d" "$d" "$(get "$f" url)" "$(get "$f" branch)" "$c" "$a" "$( [ "$(get "$f" auto)" = 1 ] && echo 1 || echo 0)")")
done
(IFS=,; echo "[${rows[*]}]")
