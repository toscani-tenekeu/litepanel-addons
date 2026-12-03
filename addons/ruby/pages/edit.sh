#!/bin/bash
# Changes an app: empty fields keep their value, "-" empties the build command, static folder or variables.
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; n="$LP_ROW_ID"; f="$APPS/$u/$n"
[[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] && [ -f "$f" ] || { echo "App not found." >&2; exit 1; }
rebuild=0
folder=$(clean_folder "${LP_INPUT_FOLDER:-}")
if [ -n "$folder" ] && [ "$folder" != "$(get "$f" folder)" ]; then
  valid_folder "$folder" || { echo "Use a folder inside your home, like apps/myapp." >&2; exit 1; }
  as_user "$u" test -d "/home/$u/$folder" || { echo "The folder $folder does not exist." >&2; exit 1; }
  setv "$f" folder "$folder"; rebuild=1
fi
[ -z "${LP_INPUT_COMMAND:-}" ] || setv "$f" command "$LP_INPUT_COMMAND"
case "${LP_INPUT_BUILD:-}" in '') ;; -) setv "$f" build "" ;; *) [ "$LP_INPUT_BUILD" = "$(get "$f" build)" ] || rebuild=1; setv "$f" build "$LP_INPUT_BUILD" ;; esac
case "${LP_INPUT_STATIC:-}" in
  '') ;;
  -) setv "$f" static "" ;;
  *) s=$(clean_folder "$LP_INPUT_STATIC"); valid_folder "$s" || { echo "Use a folder inside the app's folder for static files, like staticfiles." >&2; exit 1; }
     setv "$f" static "$s" ;;
esac
[ -z "${LP_INPUT_ENV:-}" ] || save_env "$u" "$n" "$LP_INPUT_ENV" || exit 1
write_unit "$u" "$n"
apply_proxy "$u" "$n"
echo "Saved the changes to $n."
if [ $rebuild = 1 ]; then
  start_build "$u" "$n"
  build_word "$u" "$n" "$(wait_build "$u" "$n" 90)"
elif systemctl is-enabled -q "$(unit "$u" "$n")" 2>/dev/null; then
  systemctl restart "$(unit "$u" "$n")"; sleep 2
  if systemctl is-active -q "$(unit "$u" "$n")"; then echo "$n is running."; else echo "$n did not start. Open Logs to see why."; fi
fi
