#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
detect
u="$LP_USER"; n="${LP_INPUT_NAME:-}"
[[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] || { echo "Use lowercase letters, digits and - for the name, starting with a letter." >&2; exit 1; }
install -d -m 700 "$WORKERS/$u"
[ ! -e "$WORKERS/$u/$n" ] || { echo "You already have a worker named $n." >&2; exit 1; }
folder=$(clean_wfolder "${LP_INPUT_FOLDER:-}")
valid_wfolder "$folder" || { echo "Use a folder inside your home, like sites/example.com/app." >&2; exit 1; }
folder_inside_home "$u" "$folder" || { echo "The folder $folder does not exist in your home." >&2; exit 1; }
cmd="${LP_INPUT_COMMAND:-}"; [ -n "$cmd" ] || cmd="php artisan queue:work --sleep=3 --tries=3"
case "$cmd" in *$'\n'*) echo "The command is one line." >&2; exit 1 ;; esac
v=$(worker_choice "${LP_INPUT_VERSION:-}") || exit 1
[ -n "$v" ] || v=$(default_worker_version "$u" "$folder")
ensure_worker_php "$v" || exit 1
f="$WORKERS/$u/$n"
printf 'folder=%s\ncommand=%s\nversion=%s\n' "$folder" "$cmd" "$v" > "$f"; chmod 600 "$f"
write_worker_unit "$u" "$n"
systemctl enable "$(wunit "$u" "$n")" >/dev/null 2>&1
systemctl restart "$(wunit "$u" "$n")"
echo "Worker $n is set up with PHP $v (folder $folder)."
echo "Command: $cmd"
worker_word "$u" "$n"
