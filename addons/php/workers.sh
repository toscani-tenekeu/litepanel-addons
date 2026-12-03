# Background workers (Laravel queue, schedule:work...): one systemd unit per worker, run as the account.
# Same layout as the Node.js and Python apps: a record per worker, a start script in a root-owned folder, a unit.
WORKERS="${LP_DATA_DIR:-/var/lib/litepanel-addons/data/php}/workers"   # workers/<user>/<name>: key=value lines
WSTATE=/var/lib/litepanel-phpworkers          # root, 711
WRUN=$WSTATE/run                              # <user>-<name>.sh: start script, root:<user> 750
WBIN=$WSTATE/bin                              # <user>-<name>/php: a link to the PHP binary of the worker
GIT_REPOS=/var/lib/litepanel-addons/data/git/repos

wunit() { echo "lp-phpworker-$1-$2"; }        # user name
wget_() { sed -n "s/^$2=//p" "$1" | head -1; } # file key
wsetv() { # file key value
  local f=$1 k=$2 v=$3 tmp
  tmp=$(mktemp "$f.XXXXXX")
  { grep -v "^$k=" "$f" || true; printf '%s=%s\n' "$k" "$v"; } > "$tmp"
  chmod 600 "$tmp"; mv -f "$tmp" "$f"
}
workers_of() { local f; for f in "$WORKERS/$1"/*; do [ -f "$f" ] && basename "$f"; done; return 0; }
valid_wfolder() { [[ "$1" =~ ^[A-Za-z0-9._/-]{1,200}$ ]] && [[ "/$1/" != *"/../"* ]] && [[ "/$1/" != *"/./"* ]]; }
clean_wfolder() { local f=$1; f="${f#/}"; f="${f%/}"; echo "$f"; }
as_wuser() { runuser -u "$1" -- env HOME="/home/$1" "${@:2}"; }

# Checks that a folder exists and, once links are followed, is still inside the account's home.
folder_inside_home() { # user folder
  local real
  real=$(as_wuser "$1" realpath -e -- "/home/$1/$2" 2>/dev/null) || return 1
  case "$real/" in "/home/$1/"*) [ -d "$real" ] ;; *) return 1 ;; esac
}

# The website (domain) that uses a folder: its own folder, or a Git repository's folder; empty when none.
site_version_for_folder() { # user folder
  local u=$1 f=$2 d sub rf g
  for d in ${LP_DOMAINS:-}; do
    case "$f/" in "sites/$d/"*) echo "${d}"; return 0 ;; esac
  done
  for g in "$GIT_REPOS/${u}__"*; do
    [ -f "$g" ] || continue
    rf=$(sed -n 's/^folder=//p' "$g" | head -1)
    [ -n "$rf" ] || continue
    case "$f/" in "$rf/"*) sub=${g##*/}; echo "${sub#"${u}"__}"; return 0 ;; esac
  done
  return 0
}
default_worker_version() { # user folder
  local d v; d=$(site_version_for_folder "$1" "$2"); v=""
  [ -z "$d" ] || v=$(domain_version "$d")
  echo "${v:-$(system_version)}"
}

# The command-line binary of one PHP version ("" when not installed).
worker_php_bin() { # version
  local v=$1 b
  if [ -x "/usr/bin/php$v" ]; then echo "/usr/bin/php$v"; return 0; fi
  b=$(command -v php 2>/dev/null || true)
  [ -n "$b" ] && [ "$("$b" -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;' 2>/dev/null)" = "$v" ] && echo "$b"
  return 0
}

# "Automatic", "Server default", "PHP 8.3" -> a version number ("" for Automatic).
worker_choice() { # choice
  case "$1" in ''|Automatic*) echo ""; return 0 ;; "Server default") system_version; return 0 ;; esac
  local v="${1#PHP }"; v="${v%% *}"
  valid_v "$v" || { echo "Pick a PHP version." >&2; return 1; }
  echo "$v"
}
# Checks a version against the ones the admin offers, installs it when needed.
ensure_worker_php() { # version
  local v=$1 sys; sys=$(system_version)
  if [ "$v" != "$sys" ]; then
    case " $(offered) " in *" $v "*) ;; *) echo "PHP $v is not offered on this server. Choose one of: $sys $(offered)" >&2; return 1 ;; esac
    install_version "$v" || return 1
  fi
  [ -n "$(worker_php_bin "$v")" ] || { echo "PHP $v is not installed." >&2; return 1; }
}

write_worker_unit() { # user name
  local u=$1 n=$2 f="$WORKERS/$1/$2" uid folder v bin p
  uid=$(id -u "$u"); folder=$(wget_ "$f" folder); v=$(wget_ "$f" version)
  bin=$(worker_php_bin "$v")
  install -d -m 711 "$WSTATE" "$WRUN" "$WBIN"
  install -d -m 755 "$WBIN/$u-$n"
  ln -sfn "$bin" "$WBIN/$u-$n/php"
  p="$WBIN/$u-$n:$(cat "/etc/litepanel/path/$u" 2>/dev/null || true):/usr/local/bin:/usr/bin:/bin"
  { echo '#!/bin/bash'; echo "# Managed by litePanel: starts the PHP worker $u/$n."; printf 'exec bash -c %q\n' "$(wget_ "$f" command)"; } > "$WRUN/$u-$n.sh"
  chown "root:$u" "$WRUN/$u-$n.sh"; chmod 750 "$WRUN/$u-$n.sh"
  cat > "/etc/systemd/system/$(wunit "$u" "$n").service" <<UNIT
# Managed by litePanel (PHP addon).
[Unit]
Description=litePanel PHP worker $u/$n
After=network.target

[Service]
User=$u
Group=$u
Slice=user-$uid.slice
WorkingDirectory=/home/$u/$folder
Environment=HOME=/home/$u PATH=$p LANG=C.UTF-8
ExecStart=$WRUN/$u-$n.sh
Restart=always
RestartSec=3
NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=full

[Install]
WantedBy=multi-user.target
UNIT
  systemctl daemon-reload
}

remove_worker() { # user name
  local u=$1 n=$2
  systemctl disable --now "$(wunit "$u" "$n")" >/dev/null 2>&1 || true
  rm -rf -- "/etc/systemd/system/$(wunit "$u" "$n").service" "${WRUN:?}/${u:?}-${n:?}.sh" "${WBIN:?}/${u:?}-${n:?}" "${WORKERS:?}/${u:?}/${n:?}"
  systemctl daemon-reload
}

# One line about the worker after a (re)start.
worker_word() { # user name
  sleep 2
  if systemctl is-active -q "$(wunit "$1" "$2")"; then echo "$2 is running."; else echo "$2 did not start. Open Logs to see why."; fi
}

# The JSON list of the account's workers for the page.
workers_json() { # user
  local u=$1 n f un st run out="[" first=1
  for n in $(workers_of "$u"); do
    f="$WORKERS/$u/$n"; un=$(wunit "$u" "$n")
    st=$(systemctl is-active "$un" 2>/dev/null || true)
    case "$st" in
      active) st="Running"; run=running ;;
      activating) if [ "$(systemctl show -p SubState --value "$un" 2>/dev/null)" = auto-restart ]; then st="Failed"; run=stopped; else st="Running"; run=running; fi ;;
      failed) st="Failed"; run=stopped ;;
      *) st="Stopped"; run=stopped ;;
    esac
    [ $first = 1 ] || out="$out,"; first=0
    out="$out$(python3 -c 'import json,sys; k=["id","name","folder","command","version","status","state"]; print(json.dumps(dict(zip(k, sys.argv[1:]))))' \
      "$n" "$n" "$(wget_ "$f" folder)" "$(wget_ "$f" command)" "PHP $(wget_ "$f" version)" "$st" "$run")"
  done
  echo "$out]"
}
