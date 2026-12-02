#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"
is_member "$u" || { echo "SSH access is not turned on for your account." >&2; exit 1; }
k="$LP_INPUT_KEY"
if ! [[ "$k" =~ ^(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp(256|384|521)|sk-ssh-ed25519@openssh.com|sk-ecdsa-sha2-nistp256@openssh.com)\ [A-Za-z0-9+/=]{40,}(\ [^\"\'\`\$\\]{0,200})?$ ]]; then
  echo "This doesn't look like a public key. Paste the whole line from your .pub file." >&2; exit 1
fi
tmp=$(mktemp); trap 'rm -f "${tmp:?}"' EXIT
printf '%s\n' "$k" > "$tmp"
info=$(ssh-keygen -l -f "$tmp" 2>/dev/null) || true
[ -n "$info" ] || { echo "This key is not valid." >&2; exit 1; }
if [[ "$k" == ssh-rsa* ]]; then
  bits=$(echo "$info" | awk '{print $1}')
  [ "${bits:-0}" -ge 2048 ] || { echo "RSA keys must be at least 2048 bits." >&2; exit 1; }
fi
h="/home/$u"
runuser -u "$u" -- sh -c 'umask 077; mkdir -p "$1/.ssh" && touch "$1/.ssh/authorized_keys" && chmod 700 "$1/.ssh" && chmod 600 "$1/.ssh/authorized_keys"' sh "$h"
if runuser -u "$u" -- grep -qxF -- "$k" "$h/.ssh/authorized_keys"; then echo "This key is already added."; exit 0; fi
printf '%s\n' "$k" | runuser -u "$u" -- sh -c 'cat >> "$1/.ssh/authorized_keys"' sh "$h"
echo "Key added ($(echo "$info" | awk '{print $2}'))."
