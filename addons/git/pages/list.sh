#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
rows=()
for f in "$REG/${LP_USER}__"*; do
  [ -f "$f" ] || continue
  d=$(get "$f" domain)
  c=$(git_as "$LP_USER" "$(dir_of "$LP_USER" "$d")" log -1 --format='%h %s' 2>/dev/null | head -c 80 || true)
  a="By hand"; [ "$(get "$f" auto)" = 1 ] && a="Every 10 minutes"
  s=$(deploy_state "$LP_USER" "$d")
  if systemctl is-active -q "$(deploy_unit "$LP_USER" "$d")"; then s=running; elif [ "$s" = running ]; then s=failed; fi
  case "$s" in ok) w="OK" ;; failed) w="Failed" ;; running) w="Running" ;; *) w="" ;; esac
  rows+=("$(python3 -c 'import json,sys; print(json.dumps(dict(zip(["id","domain","url","branch","folder","commit","deploy","auto","auto_on","deploying"], sys.argv[1:]))))' \
    "$d" "$d" "$(get "$f" url)" "$(get "$f" branch)" "$(folder_of "$LP_USER" "$d")" "$c" "$w" "$a" \
    "$( [ "$(get "$f" auto)" = 1 ] && echo 1 || echo 0)" "$( [ "$s" = running ] && echo yes || echo no)")")
done
(IFS=,; echo "[${rows[*]}]")
