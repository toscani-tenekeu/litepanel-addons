#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
[ -n "${LP_SETTING_REMOTE_HOST:-}" ] && [ -n "${LP_SETTING_REMOTE_USER:-}" ] || { echo "Set the remote server and user first." >&2; exit 1; }
if echo "ls" | sftp -i "$LP_DATA_DIR/id_ed25519" -P "$(num "${LP_SETTING_REMOTE_PORT:-}" 22)" -o BatchMode=yes -o ConnectTimeout=10 \
   -o StrictHostKeyChecking=accept-new -o "UserKnownHostsFile=$LP_DATA_DIR/known_hosts" -b - "$LP_SETTING_REMOTE_USER@$LP_SETTING_REMOTE_HOST" >/dev/null 2>&1; then
  echo "Connected to $LP_SETTING_REMOTE_HOST. Backups will be copied there."
else
  echo "Could not connect to $LP_SETTING_REMOTE_USER@$LP_SETTING_REMOTE_HOST. Check the address, and that the key from \"Show SSH key\" is added there." >&2
  exit 1
fi
