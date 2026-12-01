#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"
if exists_user "$u"; then
  n=$(rc --scan --pattern "$u:*" 2>/dev/null | wc -l)
  printf '[{"id":"%s","user":"%s","prefix":"%s:*","keys":%s,"engine":"%s"}]\n' "$u" "$u" "$u" "$n" "$(engine)"
else
  echo "[]"
fi
