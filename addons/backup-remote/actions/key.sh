#!/bin/bash
f=/var/lib/litepanel-addons/data/backup-remote/id_ed25519.pub
[ -f "$f" ] || { echo "Choose SFTP and save first." >&2; exit 1; }
echo "Add this line to ~/.ssh/authorized_keys of the remote user:"
echo
cat "$f"
