#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; name="${LP_INPUT_NAME:-}"; pass="${LP_INPUT_PASSWORD:-}"
[[ "$name" =~ ^[a-z0-9][a-z0-9._-]{0,19}$ ]] || { echo "Use lowercase letters, digits, . _ and - for the name (up to 20)." >&2; exit 1; }
folder=$(check_folder "${LP_INPUT_FOLDER:-}") || { echo "Use a folder inside your home, like sites/example.com/public." >&2; exit 1; }
[ ${#pass} -ge 10 ] && [ ${#pass} -le 100 ] || { echo "Use a password of 10 to 100 characters." >&2; exit 1; }
max=$(num "${LP_LIMIT_FTP_ACCOUNTS:-}" 0)   # the package's limit, if it has one
[ "$max" -gt 0 ] || max=$(num "${LP_SETTING_MAX_PER_ACCOUNT:-}" 10)
if [ "$max" -gt 0 ] && [ "$(rows_of "$u" | grep -c . || true)" -ge "$max" ]; then echo "Your package allows $max FTP accounts." >&2; exit 1; fi
login="${u}_$name"
grep -q "^$login|" "$LIST" 2>/dev/null && { echo "You already have an FTP account named $login." >&2; exit 1; }
dir="/home/$u${folder:+/$folder}"
runuser -u "$u" -- mkdir -p "$dir"
uid=$(id -u "$u"); gid=$(id -g "$u")
printf '%s\n%s\n' "$pass" "$pass" | pp useradd "$login" -u "$uid" -g "$gid" -d "$dir" >/dev/null
echo "$login|$u|$folder" >> "$LIST"
echo "FTP account $login created. It opens ~/${folder}."
echo "Server: ${LP_SETTING_PUBLIC_HOST:-$(hostname -f 2>/dev/null || hostname)}, port 21. Use \"FTP over TLS\" (explicit) in your client."
