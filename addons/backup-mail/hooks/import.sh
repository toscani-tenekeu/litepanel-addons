#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
wanted mail || exit 0
[ -d "$dir/mail" ] || { echo "mail: not in this backup"; exit 0; }
mi=/var/lib/litepanel-addons/installed/mail
[ -f "$mi/lib.sh" ] || { echo "The Mail addon is not installed here" >&2; exit 1; }
id "$u" >/dev/null 2>&1 || { echo "The account $u does not exist" >&2; exit 1; }
md=/var/lib/litepanel-addons/data/mail
# Records: this account's lines replace the same ones here; others are kept.
merge() { # file
  local src="$dir/mail/$1" dst="$md/$1" mine keep
  [ -f "$src" ] || return 0
  touch "$dst"
  # Only this account's lines from the backup (field 2 is the owner), and only the
  # chosen mailbox when one is picked.
  mine=$(mktemp); keep=$(mktemp)
  awk -F'|' -v u="$u" -v s="$sel" '$2 == u && (s == "" || $1 == s)' "$src" > "$mine"
  # Here: drop the lines the backup brings back (same first field); keep all others.
  # The files are told apart by name: an empty backup list must never empty this one.
  awk -F'|' -v m="$mine" 'FILENAME == m {k[$1] = 1; next} !($1 in k)' "$mine" "$dst" > "$keep"
  cat "$mine" >> "$keep"
  # Never shrink by more than the lines replaced (guards against any mistake above).
  if [ "$(grep -c . "$keep" || true)" -lt "$(( $(grep -c . "$dst" || true) - $(grep -c . "$mine" || true) ))" ]; then
    rm -f -- "$mine" "$keep"; echo "mail: $1 was not changed (safety check)" >&2; return 1
  fi
  mv -f "$keep" "$dst"; chmod 600 "$dst"; rm -f -- "$mine"
}
for f in mailboxes forwarders catchall; do merge "$f"; done
install -d -m 700 "$md/autoresponders"
for a in "$dir"/mail/autoresponders/*; do
  [ -e "$a" ] || continue
  [ -z "$sel" ] || [ "$(basename "$a")" = "$sel" ] || continue
  cp "$a" "$md/autoresponders/"
done
if [ -f "$dir/mail/messages.tar" ]; then
  member=(mail)
  if [ -n "$sel" ]; then member=("mail/${sel#*@}/${sel%@*}"); fi
  runuser -u "$u" -- tar -xf - -C "/home/$u" --no-same-owner --overwrite "${member[@]}" < "$dir/mail/messages.tar" 2>/dev/null || true
fi
# The mail addon rebuilds its maps and reloads Postfix and Dovecot.
( export LP_ADDON_DIR="$mi" LP_DATA_DIR="$md"; . "$mi/lib.sh"; regen
  for a in "$md"/autoresponders/*; do [ -e "$a" ] && write_sieve "$(basename "$a")" 2>/dev/null || true; done )
echo "mail: restored${sel:+ ($sel)}"
