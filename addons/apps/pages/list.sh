#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
rows=()
for f in "$REG/${LP_USER}__"*; do
  [ -f "$f" ] || continue
  d=$(get "$f" domain); v=$(get "$f" version)
  if [ -z "$v" ] && [ "$(get "$f" app)" = WordPress ]; then
    v=$(runuser -u "$LP_USER" -- cat "/home/$LP_USER/sites/$d/public/wp-includes/version.php" 2>/dev/null | sed -n "s/^\$wp_version = '\(.*\)';/\1/p" || true)
  fi
  rows+=("{\"id\":\"$d\",\"app\":\"$(get "$f" app)\",\"url\":\"$(get "$f" url)\",\"version\":\"${v:-?}\",\"database\":\"$(get "$f" db)\"}")
done
(IFS=,; echo "[${rows[*]}]")
