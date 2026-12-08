#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
n="$LP_ROW_ID"; f="$APPS/$LP_USER/$n"
[[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] && [ -f "$f" ] || { echo "This app is not yours." >&2; exit 1; }
d=$(get "$f" domain)
if [ -n "$d" ]; then echo "Domain: $d"; else echo "Domain: none (background worker)"; fi
echo "Folder: $(get "$f" folder)"
echo "Start command: $(get "$f" command)"
echo "Build command: $(get "$f" build)"
[ -z "$(get "$f" static)" ] || echo "Static folder: $(get "$f" static)"
echo "Port: $(get "$f" port)"
echo "Environment variables:"
show_env "$LP_USER" "$n"
