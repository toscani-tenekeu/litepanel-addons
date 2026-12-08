# Shared by the Node.js, Python and Ruby app addons: the same file in each of them (keep the copies identical).
# lib.sh sets LANG_TITLE and RT_PREFIX and defines: rt_ver, check_runtime, ensure_runtime, app_path,
# unit_env (extra Environment= values), deps_steps (shell lines that install the packages), detect_app
# (prints "start, build, static" separated by \x1f, guessed from the folder) and write_starter (a small app for an empty folder).
APPS="$LP_DATA_DIR/apps"            # apps/<user>/<name>: key=value lines
STATE=/var/lib/litepanel-apps       # root, 711
RUN=$STATE/run                      # <user>-<name>.sh: start script, root:<user> 750
ENVD=$STATE/env                     # <user>-<name>.env: the app's variables, <user> 600
STEPS=$STATE/steps                  # <user>-<name>.sh: install and build steps, root:<user> 750
BUILDS=$STATE/builds                # <user>-<name>.log / .state: last install and build, root only
SNIPAPP=/etc/nginx/litepanel/app
NGINX_DIR=/var/lib/litepanel-addons/installed/nginx
NGINX_DATA=/var/lib/litepanel-addons/data/nginx
# Each app addon keeps its own list; ports and domains are unique across all of them.
ALL_APPS="/var/lib/litepanel-addons/data/nodejs/apps /var/lib/litepanel-addons/data/python/apps /var/lib/litepanel-addons/data/ruby/apps /var/lib/litepanel-addons/data/runtimes/apps"
all_app_files() { local d f; for d in $ALL_APPS; do for f in "$d"/*/*; do [ -f "$f" ] && echo "$f"; done; done; return 0; }

unit() { echo "lp-app-$1-$2"; }        # user name
build_unit() { echo "lp-build-$1-$2"; }
get() { sed -n "s/^$2=//p" "$1" | head -1; }  # file key
# Sets one key of a record (one line, no newline in the value).
setv() { # file key value
  local f=$1 k=$2 v=$3 tmp
  tmp=$(mktemp "$f.XXXXXX")
  { grep -v "^$k=" "$f" || true; printf '%s=%s\n' "$k" "$v"; } > "$tmp"
  chmod 600 "$tmp"; mv -f "$tmp" "$f"
}
# AS_DIR, when set, is the folder the command starts in, entered by the account itself.
AS_DIR=""
as_user() { runuser -u "$1" -- env ${AS_DIR:+"--chdir=$AS_DIR"} HOME="/home/$1" "${@:2}"; }
apps_of() { local f; for f in "$APPS/$1"/*; do [ -f "$f" ] && basename "$f"; done; return 0; }
valid_folder() { [[ "$1" =~ ^[A-Za-z0-9._/-]{1,200}$ ]] && [[ "/$1/" != *"/../"* ]] && [[ "/$1/" != *"/./"* ]]; }
# "apps/x/" or "/apps/x" -> "apps/x"
clean_folder() { local f=$1; f="${f#/}"; f="${f%/}"; echo "$f"; }
env_file() { echo "$ENVD/$1-$2.env"; }
# The account's own tools (its PHP version...) come right after the runtime's, before the system's.
user_path() { local p; p=$(app_path "$1" "$2"); echo "${p/\/usr\/local\/bin:/\/usr\/local\/lib\/litepanel\/bin\/$3:\/usr\/local\/bin:}"; } # runtime dir user

# Asks the nginx addon to redraw one site (it serves the app when $SNIPAPP/<domain>.conf exists).
nginx_render() {
  ( export LP_ADDON_DIR="$NGINX_DIR" LP_DATA_DIR="$NGINX_DATA"
    . "$NGINX_DIR/lib.sh"
    render "$1"
    apply )
}

# Checks KEY=VALUE lines and writes the app's variables file (owned by the account, mode 600; the folder
# is root's, so it can't be swapped for a link). "-" alone empties it. Quotes around a value are optional.
save_env() { # user name text
  local u=$1 n=$2 t=$3 line k v out="" tmp
  [ "$t" = "-" ] && t=""
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%$'\r'}
    [[ "$line" =~ ^[[:space:]]*(#.*)?$ ]] && continue
    line=${line#export }
    k=${line%%=*}
    if [[ "$line" != *=* ]] || ! [[ "$k" =~ ^[A-Za-z_][A-Za-z0-9_]{0,99}$ ]]; then
      echo "Write one KEY=VALUE per line (letters, digits and _ in the key): ${line:0:40}" >&2; return 1
    fi
    case "$k" in PORT|HOME|PATH|USER|LOGNAME|SHELL|LD_*) echo "$k is set by the panel; use another name." >&2; return 1 ;; esac
    v=${line#*=}
    if [[ "$v" =~ ^\"(.*)\"$ ]] || [[ "$v" =~ ^\'(.*)\'$ ]]; then v=${BASH_REMATCH[1]}; fi
    v=${v//\\/\\\\}; v=${v//\"/\\\"}
    out+="$k=\"$v\""$'\n'
  done <<< "$t"
  install -d -m 711 "$STATE" "$ENVD"
  tmp=$(mktemp "$ENVD/.tmp.XXXXXX")
  printf '%s' "$out" > "$tmp"
  chown "$u:$u" "$tmp"; chmod 600 "$tmp"
  mv -f "$tmp" "$(env_file "$u" "$n")"
}
# The variables as the account wrote them (for Details).
show_env() { # user name
  local f; f=$(env_file "$1" "$2")
  [ -s "$f" ] || return 0
  sed -E 's/^([A-Za-z0-9_]+)="(.*)"$/\1=\2/; s/\\"/"/g; s/\\\\/\\/g' "$f"
}

write_unit() { # user name
  local u=$1 n=$2 f="$APPS/$1/$2" uid folder port runtime
  uid=$(id -u "$u"); folder=$(get "$f" folder); port=$(get "$f" port); runtime=$(get "$f" runtime)
  install -d -m 711 "$STATE" "$RUN" "$ENVD"
  { echo '#!/bin/bash'; echo "# Managed by litePanel: starts $u/$n."; printf 'exec bash -c %q\n' "$(get "$f" command)"; } > "$RUN/$u-$n.sh"
  chown "root:$u" "$RUN/$u-$n.sh"; chmod 750 "$RUN/$u-$n.sh"
  cat > "/etc/systemd/system/$(unit "$u" "$n").service" <<UNIT
# Managed by litePanel ($LANG_TITLE).
[Unit]
Description=litePanel app $u/$n
After=network.target

[Service]
User=$u
Group=$u
Slice=user-$uid.slice
WorkingDirectory=/home/$u/$folder
Environment=PORT=$port HOST=127.0.0.1 HOSTNAME=127.0.0.1 HOME=/home/$u PATH=$(user_path "$runtime" "/home/$u/$folder" "$u")
$(unit_env)
EnvironmentFile=-$(env_file "$u" "$n")
ExecStart=$RUN/$u-$n.sh
Restart=on-failure
RestartSec=3
NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=full

[Install]
WantedBy=multi-user.target
UNIT
  systemctl daemon-reload
}

# The nginx part of the app: everything goes to its port; a static folder, when set, is served by nginx
# at /static/ (it is included inside "location /", so the inner location is allowed).
write_proxy() { # domain port [static folder, absolute]
  install -d -m 755 "$SNIPAPP"
  {
    echo "# Managed by litePanel ($LANG_TITLE)."
    if [ -n "${3:-}" ]; then
      printf 'location /static/ {\n    alias %s/;\n    expires 7d;\n    access_log off;\n    try_files $uri =404;\n}\n' "$3"
    fi
    cat <<CONF
proxy_pass http://127.0.0.1:$2;
proxy_http_version 1.1;
proxy_set_header Host \$host;
proxy_set_header X-Real-IP \$remote_addr;
proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
proxy_set_header X-Forwarded-Proto \$scheme;
proxy_set_header Upgrade \$http_upgrade;
proxy_set_header Connection "upgrade";
proxy_read_timeout 300s;
CONF
  } > "$SNIPAPP/$1.conf.new"
  mv -f "$SNIPAPP/$1.conf.new" "$SNIPAPP/$1.conf"
}
# Redraws the app's nginx part (nothing for a worker without a domain).
apply_proxy() { # user name
  local f="$APPS/$1/$2" d st=""
  d=$(get "$f" domain); [ -n "$d" ] || return 0
  [ -n "$(get "$f" static)" ] && st="/home/$1/$(get "$f" folder)/$(get "$f" static)"
  write_proxy "$d" "$(get "$f" port)" "$st"
  nginx_render "$d"
}

free_port() {
  local p used
  used=$(all_app_files | xargs -r cat 2>/dev/null | sed -n 's/^port=//p')
  for p in $(seq 20000 29999); do
    case " $(echo $used) " in *" $p "*) continue ;; esac
    ss -ltnH "sport = :$p" 2>/dev/null | grep -q . && continue
    echo "$p"; return 0
  done
  return 1
}

# Guesses the start command, build command and static folder from the app's files, read as the account.
detect() { # user dir -> start<US>build<US>static (\x1f between)
  ( AS_DIR="$2"; detect_app "$1" ) 2>/dev/null || true
}

# Writes the install and build steps run as the account (a script the account can read, not change).
write_steps() { # user name
  local u=$1 n=$2 f="$APPS/$1/$2" b s
  b=$(get "$f" build)
  install -d -m 711 "$STATE" "$STEPS"
  s="$STEPS/$u-$n.sh"
  {
    echo '#!/bin/bash'
    echo "# Managed by litePanel: installs and builds $u/$n."
    echo 'set -eo pipefail'
    deps_steps "$u" "$n" | while IFS= read -r line; do
      [ -n "$line" ] || continue
      printf 'printf "\\n> %%s\\n" %q\n%s\n' "$line" "$line"
    done
    if [ -n "$b" ]; then printf 'printf "\\n> %%s\\n" %q\n%s\n' "$b" "$b"; fi
  } > "$s.new"
  chown "root:$u" "$s.new"; chmod 750 "$s.new"; mv -f "$s.new" "$s"
}

build_state() { cat "$BUILDS/$1-$2.state" 2>/dev/null | head -1 || true; }  # running / ok / failed

# Runs the install and build steps as the account in a transient unit (no time limit from the panel), then
# restarts the app. Called by build.sh, itself a transient unit started by start_build.
run_build() { # user name
  local u=$1 n=$2 f="$APPS/$1/$2" dir runtime uid log rc=0
  dir="/home/$u/$(get "$f" folder)"; runtime=$(get "$f" runtime); uid=$(id -u "$u")
  install -d -m 700 "$BUILDS"
  log="$BUILDS/$u-$n.log"
  echo running > "$BUILDS/$u-$n.state"
  echo "== $(date '+%F %T') install and build of $n" > "$log"
  if ! ensure_runtime "$runtime" >> "$log" 2>&1; then rc=1; fi
  if [ $rc = 0 ]; then
    write_steps "$u" "$n"
    systemd-run --quiet --wait --collect --uid="$u" --gid="$u" \
      -p Slice="user-$uid.slice" -p WorkingDirectory="$dir" -p EnvironmentFile=-"$(env_file "$u" "$n")" \
      -p StandardOutput=append:"$log" -p StandardError=append:"$log" -p RuntimeMaxSec=1800 \
      -p NoNewPrivileges=yes -p PrivateTmp=yes -p ProtectSystem=full -p Nice=10 \
      -E HOME="/home/$u" -E PATH="$(user_path "$runtime" "$dir" "$u")" -E LANG=C.UTF-8 -E CI=1 $(unit_env_args) \
      /bin/bash "$STEPS/$u-$n.sh" || rc=$?
  fi
  if [ $rc = 0 ]; then
    echo "== $(date '+%F %T') done" >> "$log"
    echo ok > "$BUILDS/$u-$n.state"
    if systemctl is-enabled -q "$(unit "$u" "$n")" 2>/dev/null; then
      systemctl restart "$(unit "$u" "$n")" && echo "== app restarted" >> "$log"
    fi
  else
    echo "== $(date '+%F %T') failed (exit code $rc); the app was not restarted" >> "$log"
    echo failed > "$BUILDS/$u-$n.state"
  fi
}

# Starts the install and build in the background. Fails when one is already running.
start_build() { # user name
  local u=$1 n=$2 bu args=() v
  bu=$(build_unit "$u" "$n")
  if systemctl is-active -q "$bu"; then echo "A build of $n is already running." >&2; return 1; fi
  systemctl reset-failed "$bu" >/dev/null 2>&1 || true
  install -d -m 700 "$BUILDS"; echo running > "$BUILDS/$u-$n.state"
  for v in $(compgen -e); do case "$v" in LP_ADDON_DIR|LP_DATA_DIR|LP_FAMILY|LP_SETTING_*) args+=(-E "$v=${!v}") ;; esac; done
  systemd-run --quiet --collect --no-block --unit="$bu" -p Description="litePanel: build $u/$n" "${args[@]}" \
    /bin/bash "$LP_ADDON_DIR/build.sh" "$u" "$n"
}
# Waits for the build to end, up to a number of seconds. Prints ok, failed or running.
wait_build() { # user name seconds
  local i
  for ((i = 0; i < $3; i++)); do
    systemctl is-active -q "$(build_unit "$1" "$2")" || break
    sleep 1
  done
  sleep 0.3
  build_state "$1" "$2"
}
# One line about how the build went, for the page's message.
build_word() { # user name state
  case "$3" in
    ok) sleep 2
        if systemctl is-active -q "$(unit "$1" "$2")"; then echo "Installed and built; $2 is running."
        elif systemctl is-enabled -q "$(unit "$1" "$2")" 2>/dev/null; then echo "Installed and built, but $2 did not start. Open Logs to see why."
        else echo "Installed and built; $2 is stopped. Start runs it."; fi ;;
    failed) echo "The install or build failed; $2 was not restarted. Open Logs to see why." ;;
    *) echo "Still installing and building; the list shows when it is done. Logs shows the progress." ;;
  esac
}

remove_app() { # user name
  local u=$1 n=$2 f="$APPS/$1/$2" d
  d=$(get "$f" domain)
  systemctl stop "$(build_unit "$u" "$n")" >/dev/null 2>&1 || true
  systemctl disable --now "$(unit "$u" "$n")" >/dev/null 2>&1 || true
  rm -f "/etc/systemd/system/$(unit "$u" "$n").service" "${RUN:?}/${u:?}-${n:?}.sh" "${ENVD:?}/${u:?}-${n:?}.env" \
    "${STEPS:?}/${u:?}-${n:?}.sh" "${BUILDS:?}/${u:?}-${n:?}.log" "${BUILDS:?}/${u:?}-${n:?}.state" "${f:?}"
  systemctl daemon-reload
  if [ -n "$d" ]; then rm -f "${SNIPAPP:?}/${d:?}.conf"; nginx_render "$d" || true; fi
  sync_path "$u"
}

# Takes over the apps of this language that the old combined addon (runtimes) ran: their records move
# here; the systemd units, ports and nginx files stay as they are, so nothing stops.
adopt_old_apps() {
  local old=/var/lib/litepanel-addons/data/runtimes/apps f u n
  [ -d "$old" ] || return 0
  for f in "$old"/*/*; do
    [ -f "$f" ] || continue
    case "$(get "$f" runtime)" in "$RT_PREFIX"*) ;; *) continue ;; esac
    u=$(basename "$(dirname "$f")"); n=$(basename "$f")
    install -d -m 700 "$APPS/$u"
    [ -e "$APPS/$u/$n" ] || mv -- "$f" "$APPS/$u/$n"
    # Rewrites the unit so it carries this addon's note; the app is not restarted.
    if [ -f "/etc/systemd/system/$(unit "$u" "$n").service" ]; then write_unit "$u" "$n" || true; fi
  done
  return 0
}

# Tells the Account tools addon (when installed) to refresh the accounts' PATH: one account, or all.
sync_path() { [ -x /usr/local/lib/litepanel/account-path ] && /usr/local/lib/litepanel/account-path sync "$@" >/dev/null 2>&1 || true; }

# The JSON list of the account's apps for the page.
list_json() { # user
  local u=$1 n f un st run bs bw rt out="[" first=1
  for n in $(apps_of "$u"); do
    f="$APPS/$u/$n"; un=$(unit "$u" "$n")
    # Plain words for the state: Running, Stopped or Failed. "running" tells the row's buttons what to offer.
    st=$(systemctl is-active "$un" 2>/dev/null || true)
    case "$st" in
      active) st="Running"; run=yes ;;
      activating) if [ "$(systemctl show -p SubState --value "$un" 2>/dev/null)" = auto-restart ]; then st="Failed"; run=no; else st="Running"; run=yes; fi ;;
      failed) st="Failed"; run=no ;;
      *) st="Stopped"; run=no ;;
    esac
    bs=$(build_state "$u" "$n")
    if systemctl is-active -q "$(build_unit "$u" "$n")"; then bs=running; elif [ "$bs" = running ]; then bs=failed; fi
    case "$bs" in ok) bw="OK" ;; failed) bw="Failed" ;; running) bw="Running" ;; *) bw="" ;; esac
    rt=$(list_runtime "$(get "$f" runtime)")
    [ $first = 1 ] || out="$out,"; first=0
    out="$out$(python3 -c 'import json,sys; k=["id","name","domain","runtime","folder","command","status","running","build","building"]; print(json.dumps(dict(zip(k, sys.argv[1:]))))' \
      "$n" "$n" "$(d=$(get "$f" domain); echo "${d:-Background worker}")" "$rt" "$(get "$f" folder)" "$(get "$f" command)" "$st" "$run" "$bw" "$([ "$bs" = running ] && echo yes || echo no)")"
  done
  echo "$out]"
}
