#!/bin/bash
set -euo pipefail
d=/var/lib/litepanel-addons/data/backup-remote
install -d -m 700 "$d"
case "${LP_SETTING_KIND:-SFTP}" in
  SFTP)
    [ -f "$d/id_ed25519" ] || ssh-keygen -q -t ed25519 -N '' -C "litepanel-backups@$(hostname)" -f "$d/id_ed25519"
    { echo "[remote]"; echo "type = sftp"; echo "host = ${LP_SETTING_HOST:-}"; echo "port = ${LP_SETTING_PORT:-22}"
      echo "user = ${LP_SETTING_USER:-}"; echo "key_file = $d/id_ed25519"; echo "shell_type = unix"; } > "$d/rclone.conf.new" ;;
  "S3-compatible")
    { echo "[remote]"; echo "type = s3"; echo "provider = Other"; echo "env_auth = false"
      echo "access_key_id = ${LP_SETTING_KEY_ID:-}"; echo "secret_access_key = ${LP_SETTING_SECRET:-}"
      echo "endpoint = ${LP_SETTING_ENDPOINT:-}"; echo "region = ${LP_SETTING_REGION:-}"; } > "$d/rclone.conf.new" ;;
esac
chmod 600 "$d/rclone.conf.new"; mv -f "$d/rclone.conf.new" "$d/rclone.conf"
# Where in the remote: a folder (SFTP) or bucket/folder (S3).
base="${LP_SETTING_PATH:-litepanel-backups}"; base="${base#/}"; base="${base%/}"
[[ "$base" =~ ^[A-Za-z0-9._/-]{1,200}$ ]] && [[ "/$base/" != *"/../"* ]] || { echo "Use letters, digits, . _ - and / for the folder." >&2; exit 1; }
echo "$base" > "$d/path"
if [ -n "${LP_SETTING_HOST:-}" ] && [ "${LP_SETTING_KIND:-SFTP}" = SFTP ] || [ -n "${LP_SETTING_ENDPOINT:-}" ] && [ "${LP_SETTING_KIND:-}" = "S3-compatible" ]; then
  touch "$d/configured"
else
  rm -f "$d/configured"
fi
if [ -z "${LP_SETTING_HOST:-}${LP_SETTING_ENDPOINT:-}" ]; then echo "Saved. Fill in the remote storage, then use Test."; else echo "Saved. Use Test to check the connection."; fi
