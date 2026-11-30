#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
json() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }
rows=()
for d in "$STACKS"/*/; do
  [ -f "$d/compose.yaml" ] || continue
  n=$(basename "$d")
  total=$(dc "$n" config --services 2>/dev/null | wc -l)
  running=$(docker ps --filter "label=com.docker.compose.project=lp-$n" --format '{{.Names}}' | wc -l)
  ports=$(docker ps --filter "label=com.docker.compose.project=lp-$n" --format '{{.Ports}}' | tr ',' '\n' | grep -oE '[0-9.:]*->[0-9]+/tcp' | grep -v '^:' | sort -u | tr '\n' ' ' || true)
  state="Stopped"; [ "$running" -gt 0 ] && state="Running"; [ -e "$d/.working" ] && state="Working..."
  rows+=("{\"id\":\"$n\",\"name\":\"$n\",\"state\":\"$state\",\"services\":\"$running of $total running\",\"ports\":\"$(json "${ports:-none}")\"}")
done
(IFS=,; echo "[${rows[*]}]")
