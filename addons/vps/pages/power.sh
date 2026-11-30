#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
ct="$LP_ROW_ID"; mine "$ct" || { echo "Not your VPS." >&2; exit 1; }
case "${LP_ACTION:-}" in start) incus start "$ct" ;; stop) incus stop "$ct" --timeout 30 || incus stop "$ct" --force ;; restart) incus restart "$ct" --timeout 30 || incus restart "$ct" --force ;; *) exit 1 ;; esac
echo "Done: $(incus list "$ct" --format csv -c s)."
