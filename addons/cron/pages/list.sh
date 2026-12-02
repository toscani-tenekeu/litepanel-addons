#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
json() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }
out="["; first=1
while IFS=$'\t' read -r state line; do
  [ -n "$line" ] || continue
  sched=$(printf '%s' "$line" | awk '{print $1" "$2" "$3" "$4" "$5}')
  cmd=$(printf '%s' "$line" | cut -d' ' -f6-)
  if [ "$state" = paused ]; then status="Paused"; else status="Active"; fi
  [ $first = 1 ] || out="$out,"; first=0
  out="$out{\"id\":\"$(b64 "$line")\",\"when\":\"$(describe "$sched")\",\"schedule\":\"$(json "$sched")\",\"command\":\"$(json "$cmd")\",\"status\":\"$status\"}"
done < <(jobs_all "$LP_USER")
echo "$out]"
