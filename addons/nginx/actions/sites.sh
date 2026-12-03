#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
n=0
for f in "$REG"/*; do
  [ -e "$f" ] || continue
  d=$(basename "$f"); read -r u k < "$f"
  extra=""; [ -d "$ALIASES/$d" ] && extra=" + $(ls "$ALIASES/$d" | tr '\n' ' ')"
  state=""; [ -e "$SUSP/$u" ] && state=" (suspended)"
  ssl=""; [ -e "$SNIP/ssl/$d.conf" ] && ssl=" https"
  spa=""; [ -e "$SPA/$d" ] && spa=" single-page"
  echo "$d$extra  ->  $(site_root "$u" "$d")$ssl$spa$state"
  n=$((n+1))
done
[ "$n" -gt 0 ] || echo "No sites yet. Add a domain to an account."
