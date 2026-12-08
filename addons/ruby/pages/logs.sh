#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
n="$LP_ROW_ID"
[[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] && [ -f "$APPS/$LP_USER/$n" ] || { echo "This app is not yours." >&2; exit 1; }
if [ -f "$BUILDS/$LP_USER-$n.log" ]; then
  echo "Last install and build:"
  tail -40 "$BUILDS/$LP_USER-$n.log" | sed "s/\x1b\[[0-9;?]*[A-Za-z]//g"
  echo
  echo "App output:"
fi
journalctl -u "$(unit "$LP_USER" "$n")" -n 60 --no-pager -o cat 2>/dev/null | tail -60
