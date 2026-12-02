#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ensure_files
d="$LP_INPUT_DOMAIN"; addr="$LP_INPUT_NAME@$d"
owned_domain "$d" || { echo "That domain is not yours." >&2; exit 1; }
valid_addr "$addr" || { echo "Use letters, digits, dots, - and _ for the name." >&2; exit 1; }
grep -q "^$addr|" "$MB" && { echo "$addr already exists." >&2; exit 1; }
grep -q "^$addr|" "$FW" && { echo "$addr is a forwarder. Delete the forwarder first." >&2; exit 1; }
max=$(num "${LP_LIMIT_MAILBOXES:-}" 0)   # the package's limit, if it has one
[ "$max" -gt 0 ] || max=$(num "${LP_SETTING_MAX_MAILBOXES:-}" 25)
if [ "$max" -gt 0 ] && [ "$(awk -F'|' -v u="$LP_USER" '$2==u' "$MB" | wc -l)" -ge "$max" ]; then echo "Your package allows $max email accounts." >&2; exit 1; fi
quota=$(num "${LP_INPUT_QUOTA%.*}" "$(num "${LP_SETTING_DEFAULT_QUOTA_MB:-}" 1024)")
pass="${LP_INPUT_PASSWORD:-}"; shown=0
if [ -z "$pass" ]; then pass=$(genpass 16); shown=1; fi
make_maildir "$LP_USER" "$d" "$LP_INPUT_NAME"
echo "$addr|$LP_USER|$quota|$(hash_pass "$pass")|0" >> "$MB"
regen
echo "$addr is ready."
echo "Incoming: IMAP $(mailhost) port 993 (SSL) or POP3 port 995. Outgoing: SMTP $(mailhost) port 587 (STARTTLS). Username: $addr"
if [ "$shown" = 1 ]; then echo "Password: $pass   (shown only once)"; fi
