#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
[ "$LP_ROW_ID" = "$LP_USER" ] || { echo "Not your account." >&2; exit 1; }
is_member "$LP_USER" || { echo "SSH access is not turned on for your account." >&2; exit 1; }
allow_pw || { echo "Password sign-in is not allowed on this server: use an SSH key." >&2; exit 1; }
p="$LP_INPUT_PASSWORD"
[ "${#p}" -ge 10 ] || { echo "Use at least 10 characters." >&2; exit 1; }
printf '%s:%s\n' "$LP_USER" "$p" | chpasswd
passwd -u "$LP_USER" >/dev/null 2>&1 || true
echo "Password set. Sign in with it over SSH as $LP_USER."
