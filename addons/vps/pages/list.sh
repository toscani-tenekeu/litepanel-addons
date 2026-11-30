#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
host=$(pubhost); rows=()
for f in "$WORK/lp-$LP_USER-"*; do
  [ -e "$f" ] || continue
  n=$(basename "$f"); short=${n#"lp-$LP_USER-"}
  st="Creating..."
  if grep -q '^ERROR: ' "$f" 2>/dev/null; then st="Failed: $(grep '^ERROR: ' "$f" | tail -1 | cut -c8- | tr -d '"\\' | tr -cd '[:print:]' | cut -c1-160)"; fi
  rows+=("{\"id\":\"$n\",\"name\":\"$short\",\"os\":\"\",\"state\":\"$st\",\"ssh\":\"\",\"size\":\"\",\"deletable\":$( [[ "$st" == Failed* ]] && echo true || echo false )}")
done
while IFS=$'\t' read -r n state img port cpu mem; do
  [ -n "${n:-}" ] || continue
  [ -e "$WORK/$n" ] && continue
  short=${n#"lp-$LP_USER-"}
  rows+=("{\"id\":\"$n\",\"name\":\"$short\",\"os\":\"$img\",\"state\":\"$state\",\"ssh\":\"ssh root@$host -p $port\",\"size\":\"$cpu CPU, $mem\"}")
done < <(incus list --format json 2>/dev/null | jq -r --arg u "$LP_USER" '.[] | select(.config["user.litepanel.owner"] == $u) | [.name, .status, (.config["user.litepanel.image"] // ""), (.config["user.litepanel.sshport"] // ""), (.config["limits.cpu"] // ""), (.config["limits.memory"] // "")] | @tsv')
(IFS=,; echo "[${rows[*]}]")
