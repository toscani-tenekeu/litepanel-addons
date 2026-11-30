#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
any=0
for dir in "$CERTS"/*/; do
  [ -f "$dir/names" ] || continue
  any=1
  issued=$(cat "$dir/issued_at"); test=""; [ "$(cat "$dir/staging" 2>/dev/null)" = 1 ] && test=" (test certificate)"
  echo "$(basename "$dir"): $(cat "$dir/names")"
  echo "  issued $(date -d @"$issued" '+%Y-%m-%d'), renews after $(date -d @"$((issued + 60*86400))" '+%Y-%m-%d')$test"
done
[ "$any" = 1 ] || echo "No certificates yet."
