#!/bin/bash
# For a new server: brings back the newest whole-panel backup, to restore it from All backups.
set -euo pipefail
. "$LP_ADDON_DIR/lib.sh"
[ -s "$RCONF" ] || { echo "Set the remote storage first." >&2; exit 1; }
base=$(cat "$RPATH_FILE")
latest=$(rclone --config "$RCONF" lsf "remote:$base/_panel/" --include 'panel-*.tar.gz' 2>/dev/null | sort | tail -1)
[ -n "$latest" ] || { echo "No whole-panel backup on the remote storage." >&2; exit 1; }
install -d -m 700 /var/backups/litepanel/_panel
rclone --config "$RCONF" copyto "remote:$base/_panel/$latest" "/var/backups/litepanel/_panel/$latest"
chmod 600 "/var/backups/litepanel/_panel/$latest"
echo "$latest is here. Restore it from All backups."
