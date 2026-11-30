#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
[ -d "$STORE" ] || { echo "No backups yet."; exit 0; }
any=0
for d in "$STORE"/*/; do
  [ -d "$d" ] || continue
  any=1; u=$(basename "$d"); n=$(ls -1 "$d/$u"-*.tar.gz 2>/dev/null | wc -l)
  last=$(ls -1t "$d/$u"-*.tar.gz 2>/dev/null | head -1 || true)
  echo "$u: $n backup(s), $(du -sh "$d" | cut -f1)${last:+, newest $(basename "$last")}"
done
[ "$any" = 1 ] || echo "No backups yet."
echo; echo "Total: $(du -sh "$STORE" | cut -f1). Free: $(df -h --output=avail "$STORE" | tail -1 | tr -d ' ')."
