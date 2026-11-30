#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
[ "$LP_ROW_ID" = "$LP_USER" ] || { echo "Not your account." >&2; exit 1; }
p="$LP_INPUT_PASSWORD"
[ "${#p}" -ge 10 ] || { echo "Use at least 10 characters." >&2; exit 1; }
printf '%s:%s\n' "$LP_USER" "$p" | chpasswd
passwd -u "$LP_USER" >/dev/null 2>&1 || true
echo "Password set. Sign in to $(hostname -f 2>/dev/null || hostname), port $(ssh_port), as $LP_USER."
