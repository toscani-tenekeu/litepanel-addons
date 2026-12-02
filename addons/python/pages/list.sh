#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
out="["; first=1
for n in $(apps_of "$LP_USER"); do
  f="$APPS/$LP_USER/$n"
  u=$(unit "$LP_USER" "$n")
  # Plain words for the state: Running, Stopped or Failed. "running" tells the row's buttons what to offer.
  st=$(systemctl is-active "$u" 2>/dev/null || true)
  case "$st" in
    active) st="Running"; run=yes ;;
    activating) if [ "$(systemctl show -p SubState --value "$u" 2>/dev/null)" = auto-restart ]; then st="Failed"; run=no; else st="Running"; run=yes; fi ;;
    failed) st="Failed"; run=no ;;
    *) st="Stopped"; run=no ;;
  esac
  rt=$(get "$f" runtime)
  [ "$rt" = "Python" ] && rt="Python $(python3 -c 'import sys; print("%d.%d" % sys.version_info[:2])') (system)" || true
  [ $first = 1 ] || out="$out,"; first=0
  out="$out$(printf '{"id":"%s","name":"%s","domain":"%s","runtime":"%s","folder":"%s","command":%s,"status":"%s","running":"%s"}' \
    "$n" "$n" "$(get "$f" domain)" "$rt" "$(get "$f" folder)" "$(get "$f" command | python3 -c 'import json,sys; print(json.dumps(sys.stdin.read().strip()))')" "$st" "$run")"
done
echo "$out]"
