#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; d="$STORE/$u"; rows=()
[ -e "$d/.running" ] && rows+=("{\"id\":\"running\",\"date\":\"Backing up now...\",\"size\":\"\",\"contents\":\"\",\"deletable\":false}")
[ -e "$d/.restoring" ] && rows+=("{\"id\":\"restoring\",\"date\":\"Restoring now...\",\"size\":\"\",\"contents\":\"\",\"deletable\":false}")
for f in $(ls -1t "$d/$u"-*.tar.gz 2>/dev/null); do
  n=$(basename "$f"); ts=${n#"$u-"}; ts=${ts%.tar.gz}
  dbs=$(tar -tzf "$f" 2>/dev/null | grep -c '^databases/.*\.sql$' || true)
  rows+=("{\"id\":\"$n\",\"date\":\"${ts:0:4}-${ts:4:2}-${ts:6:2} ${ts:9:2}:${ts:11:2}\",\"size\":\"$(human "$(stat -c %s "$f")")\",\"contents\":\"Files + ${dbs:-0} database(s)\"}")
done
(IFS=,; echo "[${rows[*]}]")
