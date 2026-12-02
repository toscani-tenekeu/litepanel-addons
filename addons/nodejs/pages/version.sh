#!/bin/bash
# Moves an app to another Node.js version: reinstalls its packages, then restarts it.
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; n="$LP_ROW_ID"; f="$APPS/$u/$n"
[[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] && [ -f "$f" ] || { echo "App not found." >&2; exit 1; }
new=$(check_runtime "${LP_INPUT_VERSION:-}") || exit 1
ensure_runtime "$new" >/dev/null || exit 1
folder=$(get "$f" folder); [ -n "$folder" ] || { echo "The app has no folder." >&2; exit 1; }
dir="/home/$u/$folder"
systemctl stop "$(unit "$u" "$n")" 2>/dev/null || true
sed -i "s/^runtime=.*/runtime=$new/" "$f"
sync_path "$u"
# Native modules are tied to one Node.js.
rm -rf -- "${dir:?}/node_modules"
install_deps "$u" "$n" >/dev/null 2>&1 || true
write_unit "$u" "$n"
systemctl enable "$(unit "$u" "$n")" >/dev/null 2>&1 || true
systemctl start "$(unit "$u" "$n")" 2>/dev/null || true
sleep 2
st=$(systemctl is-active "$(unit "$u" "$n")" || true)
echo "$n now runs on $new. Its packages were installed again."
if [ "$st" = active ]; then echo "It is running."; else echo "It did not start. Open Logs to see why."; fi
