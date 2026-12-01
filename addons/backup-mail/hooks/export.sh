#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
wanted mail || exit 0
md=/var/lib/litepanel-addons/data/mail
[ -d "$md" ] || exit 0
mkdir -p "$dir/mail/autoresponders"
for f in mailboxes forwarders catchall; do
  awk -F'|' -v u="$u" '$2 == u' "$md/$f" 2>/dev/null > "$dir/mail/$f" || true
done
while IFS='|' read -r addr _; do
  [ -f "$md/autoresponders/$addr" ] && cp "$md/autoresponders/$addr" "$dir/mail/autoresponders/"
done < "$dir/mail/mailboxes"
if [ -d "/home/$u/mail" ]; then
  tar -cf "$dir/mail/messages.tar" --warning=no-file-changed -C "/home/$u" mail || [ $? -eq 1 ]
fi
echo "mail: $(grep -c . "$dir/mail/mailboxes" || true) mailbox(es)"
