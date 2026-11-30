#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
php -v | head -1
echo "Service: $SVC ($(systemctl is-active "$SVC"))"
echo
echo "Pools:"
for f in "$POOLD"/lp-*.conf; do
  if [ -e "$f" ]; then
    u=$(basename "$f" .conf); u=${u#lp-}
    running=$(pgrep -c -u "$u" -f "php-fpm: pool lp-$u" || true)
    echo "  $u  (${running:-0} running)"
  fi
done
