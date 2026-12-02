# Shared by the Python app scripts.
set -euo pipefail
cd /
APPS="$LP_DATA_DIR/apps"        # apps/<user>/<name>: key=value lines
RUN=/var/lib/litepanel-apps/run  # <user>-<name>.sh: the start script, readable by that account only
SNIPAPP=/etc/nginx/litepanel/app
NGINX_DIR=/var/lib/litepanel-addons/installed/nginx
NGINX_DATA=/var/lib/litepanel-addons/data/nginx
# Each app addon keeps its own list; ports and domains are unique across all of them.
ALL_APPS="/var/lib/litepanel-addons/data/nodejs/apps /var/lib/litepanel-addons/data/python/apps /var/lib/litepanel-addons/data/ruby/apps /var/lib/litepanel-addons/data/runtimes/apps"
all_app_files() { local d f; for d in $ALL_APPS; do for f in "$d"/*/*; do [ -f "$f" ] && echo "$f"; done; done; return 0; }
PY_ROOT=/opt/litepanel/python

py_versions() { local v="${LP_SETTING_PYTHON_VERSIONS:-3.13 3.14 3.12}"; echo "$v" | tr -cs '0-9.' ' '; }
default_py() { set -- $(py_versions); echo "${1:-3.13}"; }

# "Python 3.12" -> 3.12; the old value "Python" is the system Python.
rt_ver() { case "$1" in "Python "*) echo "${1#Python }" ;; *) echo system ;; esac; }
rt_name() { if [ "$1" = system ]; then echo "Python"; else echo "Python $1"; fi; }
# Checks a choice against the versions the admin offers. Prints the normalised runtime.
check_runtime() { # "Python 3.12"
  local v; v=$(rt_ver "$1")
  [ "$v" = system ] && { echo "Python"; return 0; }
  case " $(py_versions) " in *" $v "*) echo "Python $v" ;; *) echo "Python $v is not offered on this server. Choose one of: $(py_versions)" >&2; return 1 ;; esac
}
# Installs what the runtime needs, the first time an app uses it.
ensure_runtime() { local v; v=$(rt_ver "$1"); [ "$v" = system ] || install_python "$v"; }
python_bin() { local v; v=$(rt_ver "$1"); if [ "$v" = system ]; then echo python3; else echo "$PY_ROOT/$v/bin/python3"; fi; }
# PATH for an app of this runtime (its virtual environment first).
app_path() { echo "$2/.venv/bin:/usr/local/bin:/usr/bin:/bin"; } # runtime folder

# Installs a Python version from python-build-standalone (the builds uv uses), checked against the release's SHA-256.
install_python() { # 3.12
  local v=$1 meta url want tmp got
  [[ "$v" =~ ^3\.[0-9]{1,2}$ ]] || { echo "Unknown Python version." >&2; return 1; }
  [ -x "$PY_ROOT/$v/bin/python3" ] && return 0
  meta=$(curl -fsSL --max-time 30 https://api.github.com/repos/astral-sh/python-build-standalone/releases/latest)
  read -r url want < <(printf '%s' "$meta" | python3 -c '
import json, re, sys
v = sys.argv[1]
for a in json.load(sys.stdin)["assets"]:
    if re.fullmatch(r"cpython-" + re.escape(v) + r"\.[0-9]+\+[0-9]+-x86_64-unknown-linux-gnu-install_only_stripped\.tar\.gz", a["name"]):
        print(a["browser_download_url"], (a.get("digest") or "").removeprefix("sha256:")); break' "$v")
  [ -n "${url:-}" ] && [ -n "${want:-}" ] || { echo "Python $v was not found in the prebuilt releases." >&2; return 1; }
  tmp=$(mktemp)
  curl -fsSL --proto =https --max-time 600 -o "$tmp" "$url"
  got=$(sha256sum "$tmp" | cut -d' ' -f1)
  [ "$got" = "$want" ] || { rm -f -- "$tmp"; echo "The Python download didn't match its checksum." >&2; return 1; }
  install -d -m 755 "$PY_ROOT" "$PY_ROOT/$v.new"
  tar -xzf "$tmp" -C "$PY_ROOT/$v.new" --strip-components=1 --no-same-owner
  rm -f -- "$tmp"
  chmod -R go+rX "$PY_ROOT/$v.new"
  rm -rf -- "${PY_ROOT:?}/${v:?}"; mv "$PY_ROOT/$v.new" "$PY_ROOT/$v"
  echo "Python $("$PY_ROOT/$v/bin/python3" --version | cut -d' ' -f2) installed."
  sync_path
}

unit() { echo "lp-app-$1-$2"; }  # user name
get() { sed -n "s/^$2=//p" "$1" | head -1; }  # file key

# Asks the nginx addon to redraw one site (it serves the app when $SNIPAPP/<domain>.conf exists).
nginx_render() {
  ( export LP_ADDON_DIR="$NGINX_DIR" LP_DATA_DIR="$NGINX_DATA"
    . "$NGINX_DIR/lib.sh"
    render "$1"
    apply )
}

write_unit() { # user name
  local u=$1 n=$2 f="$APPS/$1/$2" uid folder port runtime extra=""
  uid=$(id -u "$u"); folder=$(get "$f" folder); port=$(get "$f" port); runtime=$(get "$f" runtime)
  install -d -m 711 /var/lib/litepanel-apps "$RUN"
  { echo '#!/bin/bash'; echo "# Managed by litePanel: starts $u/$n."; printf 'exec bash -c %q\n' "$(get "$f" command)"; } > "$RUN/$u-$n.sh"
  chown "root:$u" "$RUN/$u-$n.sh"; chmod 750 "$RUN/$u-$n.sh"
  cat > "/etc/systemd/system/$(unit "$u" "$n").service" <<UNIT
# Managed by litePanel (Python apps).
[Unit]
Description=litePanel app $u/$n
After=network.target

[Service]
User=$u
Group=$u
Slice=user-$uid.slice
WorkingDirectory=/home/$u/$folder
Environment=PORT=$port HOST=127.0.0.1 HOME=/home/$u PATH=$(app_path "$runtime" "/home/$u/$folder")
$extra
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

write_proxy() { # domain port
  install -d -m 755 "$SNIPAPP"
  cat > "$SNIPAPP/$1.conf" <<CONF
# Managed by litePanel (Python apps).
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

as_user() { runuser -u "$1" -- env HOME="/home/$1" "${@:2}"; }

# Installs the app's packages as the account (pip install -r requirements.txt, in a virtual environment).
install_deps() { # user name
  local u=$1 f="$APPS/$1/$2" dir runtime
  dir="/home/$u/$(get "$f" folder)"; runtime=$(get "$f" runtime)
  [ -x "$dir/.venv/bin/python" ] || as_user "$u" "$(python_bin "$runtime")" -m venv "$dir/.venv"
  [ -f "$dir/requirements.txt" ] && ( cd "$dir" && as_user "$u" "$dir/.venv/bin/pip" install -q -r requirements.txt 2>&1 | tail -5 )
  return 0
}

apps_of() { local f; for f in "$APPS/$1"/*; do [ -f "$f" ] && basename "$f"; done; return 0; }

remove_app() { # user name
  local u=$1 n=$2 f="$APPS/$1/$2" d
  d=$(get "$f" domain)
  systemctl disable --now "$(unit "$u" "$n")" >/dev/null 2>&1 || true
  rm -f "/etc/systemd/system/$(unit "$u" "$n").service" "${RUN:?}/${u:?}-${n:?}.sh" "${f:?}"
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
    case "$(get "$f" runtime)" in Python*) ;; *) continue ;; esac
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
