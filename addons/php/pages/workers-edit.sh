#!/bin/bash
# Changes a worker: empty fields keep their value. Restarts it when it is running.
. "$LP_ADDON_DIR/lib.sh"
detect
u="$LP_USER"; n="$LP_ROW_ID"; f="$WORKERS/$u/$n"
[[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] && [ -f "$f" ] || { echo "Worker not found." >&2; exit 1; }
folder=$(clean_wfolder "${LP_INPUT_FOLDER:-}")
if [ -n "$folder" ] && [ "$folder" != "$(wget_ "$f" folder)" ]; then
  valid_wfolder "$folder" || { echo "Use a folder inside your home, like sites/example.com/app." >&2; exit 1; }
  folder_inside_home "$u" "$folder" || { echo "The folder $folder does not exist in your home." >&2; exit 1; }
  wsetv "$f" folder "$folder"
fi
if [ -n "${LP_INPUT_COMMAND:-}" ]; then
  case "$LP_INPUT_COMMAND" in *$'\n'*) echo "The command is one line." >&2; exit 1 ;; esac
  wsetv "$f" command "$LP_INPUT_COMMAND"
fi
case "${LP_INPUT_VERSION:-}" in
  ''|Keep*) ;;
  *) v=$(worker_choice "$LP_INPUT_VERSION") || exit 1
     [ -n "$v" ] || v=$(default_worker_version "$u" "$(wget_ "$f" folder)")
     ensure_worker_php "$v" || exit 1
     wsetv "$f" version "$v" ;;
esac
write_worker_unit "$u" "$n"
echo "Saved the changes to $n."
if systemctl is-enabled -q "$(wunit "$u" "$n")" 2>/dev/null; then
  systemctl restart "$(wunit "$u" "$n")"; worker_word "$u" "$n"
fi
