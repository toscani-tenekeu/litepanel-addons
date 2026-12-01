#!/bin/bash
set -euo pipefail
. "$LP_ADDON_DIR/lib.sh"
[ -s "$RCONF" ] || { echo "Set the remote storage first." >&2; exit 1; }
base=$(cat "$RPATH_FILE")
t=$(mktemp); echo "litePanel test $(date)" > "$t"
if rclone --config "$RCONF" copyto "$t" "remote:$base/.litepanel-test" --retries 1 --contimeout 15s 2>/tmp/rclone-err.$$; then
  rclone --config "$RCONF" deletefile "remote:$base/.litepanel-test" >/dev/null 2>&1 || true
  echo "It works: backups can be written to $base."
else
  echo "The remote storage refused: $(tail -2 /tmp/rclone-err.$$)" >&2; rm -f "$t" /tmp/rclone-err.$$; exit 1
fi
rm -f "$t" /tmp/rclone-err.$$
