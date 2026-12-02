#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; h="/home/$u"; id="$LP_ROW_ID"
[[ "$id" =~ ^[0-9a-f]{12}$ ]] || { echo "Unknown key." >&2; exit 1; }
tmp=$(mktemp); trap 'rm -f "${tmp:?}"' EXIT
runuser -u "$u" -- cat "$h/.ssh/authorized_keys" 2>/dev/null | while IFS= read -r line; do
  [ "$(printf '%s' "$line" | sha1sum | cut -c1-12)" = "$id" ] || printf '%s\n' "$line"
done > "$tmp" || true
runuser -u "$u" -- sh -c 'cat > "$1/.ssh/authorized_keys"' sh "$h" < "$tmp"
echo "Key removed."
