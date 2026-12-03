#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; n="${LP_INPUT_NAME:-}"; d="${LP_INPUT_DOMAIN:-}"; rt="${LP_INPUT_RUNTIME:-$RT_PREFIX}"
[[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] || { echo "Use lowercase letters, digits and - for the name, starting with a letter." >&2; exit 1; }
# A background worker (a queue, a bot) has no website: no domain, nothing in nginx.
case "${LP_INPUT_WORKER:-}" in 1|true) d="" ;; *)
  case " ${LP_DOMAINS:-} " in *" $d "*) ;; *) echo "Pick one of your domains." >&2; exit 1 ;; esac ;;
esac
rt=$(check_runtime "$rt") || exit 1
install -d -m 700 "$APPS/$u"
[ ! -e "$APPS/$u/$n" ] || { echo "You already have an app named $n." >&2; exit 1; }
if [ -n "$d" ]; then for f in $(all_app_files); do [ "$(get "$f" domain)" = "$d" ] && { echo "$d already runs an app." >&2; exit 1; }; done; fi
max="${LP_SETTING_MAX_APPS:-5}"; case "$max" in ''|*[!0-9]*) max=5 ;; esac
if [ "$max" -gt 0 ] && [ "$(apps_of "$u" | grep -c . || true)" -ge "$max" ]; then echo "Your account can have $max apps." >&2; exit 1; fi
folder=$(clean_folder "${LP_INPUT_FOLDER:-}"); [ -n "$folder" ] || folder="apps/$n"
valid_folder "$folder" || { echo "Use a folder inside your home, like apps/myapp." >&2; exit 1; }
static=$(clean_folder "${LP_INPUT_STATIC:-}")
[ -z "$static" ] || valid_folder "$static" || { echo "Use a folder inside the app's folder for static files, like staticfiles." >&2; exit 1; }
cmd="${LP_INPUT_COMMAND:-}"; build="${LP_INPUT_BUILD:-}"
ensure_runtime "$rt" >/dev/null || exit 1
port=$(free_port) || { echo "No free port for a new app." >&2; exit 1; }
dir="/home/$u/$folder"
# The folder belongs to the account; create it (and parents) as the account.
as_user "$u" mkdir -p "$dir"
if [ -z "$(as_user "$u" ls -A "$dir")" ]; then write_starter "$u" "$dir"; fi
# Empty fields are guessed from the app's files (Next.js, Express, Django, Flask, Rails...).
IFS=$'\x1f' read -r g_cmd g_build g_static < <(detect "$u" "$dir"; echo) || true
[ -n "$cmd" ] || cmd="${g_cmd:-}"; [ -n "$cmd" ] || cmd=$(default_command)
[ -n "$build" ] || build="${g_build:-}"
[ -n "$static" ] || static="${g_static:-}"
save_env "$u" "$n" "${LP_INPUT_ENV:-}" || exit 1
printf 'domain=%s\nruntime=%s\nfolder=%s\nport=%s\ncommand=%s\nbuild=%s\nstatic=%s\n' "$d" "$rt" "$folder" "$port" "$cmd" "$build" "$static" > "$APPS/$u/$n"
chmod 600 "$APPS/$u/$n"
sync_path "$u"
write_unit "$u" "$n"
systemctl enable "$(unit "$u" "$n")" >/dev/null 2>&1
apply_proxy "$u" "$n"
if [ -n "$d" ]; then echo "App $n is set up on $d with $rt (folder $folder, port $port)."
else echo "App $n is set up as a background worker with $rt (folder $folder)."; fi
echo "Start command: $cmd"
[ -z "$build" ] || echo "Build command: $build"
# Installing and building can take minutes: it runs in the background, then the app starts.
start_build "$u" "$n"
build_word "$u" "$n" "$(wait_build "$u" "$n" 75)"
