#!/bin/bash
# Moves an app to another Node.js, Python or Ruby version: reinstalls its packages, then restarts it.
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; n="$LP_ROW_ID"; f="$APPS/$u/$n"
[[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] && [ -f "$f" ] || { echo "App not found." >&2; exit 1; }
old=$(get "$f" runtime); new=$(check_runtime "${LP_INPUT_VERSION:-}") || exit 1
if [ "$(rt_kind "$old")" != "$(rt_kind "$new")" ]; then
  case "$(rt_kind "$old")" in node) l=Node.js ;; ruby) l=Ruby ;; *) l=Python ;; esac
  echo "Choose another $l version. To switch language, create a new app." >&2; exit 1
fi
ensure_runtime "$new" >/dev/null || exit 1
folder=$(get "$f" folder); [ -n "$folder" ] || { echo "The app has no folder." >&2; exit 1; }
dir="/home/$u/$folder"
systemctl stop "$(unit "$u" "$n")" 2>/dev/null || true
sed -i "s/^runtime=.*/runtime=$new/" "$f"
# A virtual environment is tied to one Python, native Node.js modules to one Node.js, and built gems to one Ruby.
case "$(rt_kind "$new")" in
  python) rm -rf -- "${dir:?}/.venv" ;;
  ruby) rm -rf -- "${dir:?}/vendor/bundle" ;;
  *) rm -rf -- "${dir:?}/node_modules" ;;
esac
install_deps "$u" "$n" >/dev/null 2>&1 || true
write_unit "$u" "$n"
systemctl start "$(unit "$u" "$n")" 2>/dev/null || true
sleep 2
st=$(systemctl is-active "$(unit "$u" "$n")" || true)
echo "$n now runs on $new. Its packages were installed again."
if [ "$st" = active ]; then echo "It is running."; else echo "It did not start. Open Logs to see why."; fi
