# Shared by backup-remote (also sourced by the Backups addon to send each new backup).
RCONF=/var/lib/litepanel-addons/data/backup-remote/rclone.conf
RPATH_FILE=/var/lib/litepanel-addons/data/backup-remote/path
# Copies one file to the remote storage, into <base>/<folder>/.
push_file() { # file folder
  # Nothing to do until a remote storage is set.
  [ -s "$RCONF" ] && [ -f "${RCONF%/*}/configured" ] || return 0
  local base; base=$(cat "$RPATH_FILE" 2>/dev/null || echo litepanel-backups)
  rclone --config "$RCONF" copyto "$1" "remote:$base/$2/$(basename "$1")" --retries 3 --low-level-retries 5 >/dev/null || return 1
  rclone --config "$RCONF" copyto "$1.json" "remote:$base/$2/$(basename "$1").json" --retries 3 >/dev/null 2>&1 || true
  echo "Copied to the remote storage."
}
