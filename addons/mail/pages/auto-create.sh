#!/bin/bash
# An automatic reply ("out of office") for one mailbox.
. "$LP_ADDON_DIR/lib.sh"
ensure_files
a=$(printf '%s' "${LP_INPUT_ADDRESS:-}" | tr 'A-Z' 'a-z')
[ "$(mb_user "$a")" = "$LP_USER" ] || { echo "Pick one of your email accounts." >&2; exit 1; }
subj="${LP_INPUT_SUBJECT:-}"; msg="${LP_INPUT_MESSAGE:-}"; days=$(num "${LP_INPUT_DAYS:-}" 1)
[ -n "$subj" ] && [ ${#subj} -le 200 ] || { echo "Enter a subject (200 characters at most)." >&2; exit 1; }
[ -n "$msg" ] && [ ${#msg} -le 5000 ] || { echo "Enter the message (5000 characters at most)." >&2; exit 1; }
[ "$days" -ge 1 ] && [ "$days" -le 30 ] || days=1
printf 'subject=%s\ndays=%s\nmessage=%s\n' "$(printf '%s' "$subj" | tr -d '\n')" "$days" "$msg" > "$AR/$a"; chmod 600 "$AR/$a"
write_sieve "$a"
echo "$a now answers automatically: $subj"
echo "Each sender gets the reply at most once every $days day(s)."
