#!/bin/bash
# Moves an app to another version: its packages are installed again (in the background), then it restarts.
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; n="$LP_ROW_ID"; f="$APPS/$u/$n"
[[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] && [ -f "$f" ] || { echo "App not found." >&2; exit 1; }
new=$(check_runtime "${LP_INPUT_VERSION:-}") || exit 1
ensure_runtime "$new" >/dev/null || exit 1
folder=$(get "$f" folder); [ -n "$folder" ] || { echo "The app has no folder." >&2; exit 1; }
systemctl is-active -q "$(build_unit "$u" "$n")" && { echo "A build of $n is already running." >&2; exit 1; }
systemctl stop "$(unit "$u" "$n")" 2>/dev/null || true
setv "$f" runtime "$new"
sync_path "$u"
reset_packages "$u" "/home/$u/$folder"
write_unit "$u" "$n"
systemctl enable "$(unit "$u" "$n")" >/dev/null 2>&1 || true
echo "$n now runs on $new. Its packages are installed again."
start_build "$u" "$n"
build_word "$u" "$n" "$(wait_build "$u" "$n" 90)"
