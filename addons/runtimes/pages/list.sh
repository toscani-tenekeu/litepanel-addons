#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
out="["; first=1
for n in $(apps_of "$LP_USER"); do
  f="$APPS/$LP_USER/$n"
  # One page per language: LP_RT_KIND=node|python keeps only its apps.
  case "${LP_RT_KIND:-}:$(get "$f" runtime)" in node:Python*|python:Node.js*) continue ;; esac
  st=$(systemctl is-active "$(unit "$LP_USER" "$n")" 2>/dev/null || true)
  case "$st" in active) st="Running" ;; activating) st="Starting" ;; failed) st="Failed" ;; *) st="Stopped" ;; esac
  rt=$(get "$f" runtime); [ "$rt" = "Node.js" ] && rt="Node.js $(default_node)"; [ "$rt" = "Python" ] && rt="Python $(python3 -c 'import sys; print("%d.%d" % sys.version_info[:2])') (system)"
  [ $first = 1 ] || out="$out,"; first=0
  out="$out$(printf '{"id":"%s","name":"%s","domain":"%s","runtime":"%s","folder":"%s","command":%s,"status":"%s"}' \
    "$n" "$n" "$(get "$f" domain)" "$rt" "$(get "$f" folder)" "$(get "$f" command | python3 -c 'import json,sys; print(json.dumps(sys.stdin.read().strip()))')" "$st")"
done
echo "$out]"
