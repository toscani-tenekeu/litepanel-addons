#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
rows=()
for f in "$REG/${LP_USER}__"*; do
  [ -f "$f" ] || continue
  d=$(get "$f" domain); root="/home/$LP_USER/sites/$d/public"
  v=$(sed -n "s/^\$wp_version = '\(.*\)';/\1/p" "$root/wp-includes/version.php" 2>/dev/null || true)
  rows+=("{\"id\":\"$d\",\"app\":\"$(get "$f" app)\",\"url\":\"$(get "$f" url)\",\"version\":\"${v:-?}\",\"database\":\"$(get "$f" db)\"}")
done
(IFS=,; echo "[${rows[*]}]")
