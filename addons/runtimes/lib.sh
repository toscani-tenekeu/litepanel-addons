# Shared by the "Node.js and Python apps" addon scripts.
set -euo pipefail
cd /
NODE_ROOT=/opt/litepanel/node
PY_ROOT=/opt/litepanel/python
APPS="$LP_DATA_DIR/apps"        # apps/<user>/<name>: key=value lines
RUN=/var/lib/litepanel-apps/run  # <user>-<name>.sh: the start script, readable by that account only
SNIPAPP=/etc/nginx/litepanel/app
NGINX_DIR=/var/lib/litepanel-addons/installed/nginx
NGINX_DATA=/var/lib/litepanel-addons/data/nginx

node_versions() { local v="${LP_SETTING_NODE_VERSIONS:-24 26 22}"; echo "$v" | tr -cs '0-9' ' '; }
default_node() { set -- $(node_versions); echo "${1:-24}"; }
py_versions() { local v="${LP_SETTING_PYTHON_VERSIONS:-3.13 3.14 3.12}"; echo "$v" | tr -cs '0-9.' ' '; }
default_py() { set -- $(py_versions); echo "${1:-3.13}"; }

# "Node.js 22" / "Python 3.12" / old values "Node.js" and "Python" -> kind and version.
rt_kind() { case "$1" in Node.js*) echo node ;; *) echo python ;; esac; }
rt_ver() {
  case "$1" in
    "Node.js") default_node ;; "Node.js "*) echo "${1#Node.js }" ;;
    "Python") echo system ;; "Python "*) echo "${1#Python }" ;;
  esac
}
# Checks a choice against the versions the admin offers. Prints the normalised runtime.
check_runtime() { # "Node.js 22"
  local k v; k=$(rt_kind "$1"); v=$(rt_ver "$1")
  if [ "$k" = node ]; then
    case " $(node_versions) " in *" $v "*) echo "Node.js $v" ;; *) echo "Node.js $v is not offered on this server. Choose one of: $(node_versions)" >&2; return 1 ;; esac
  else
    [ "$v" = system ] && { echo "Python"; return 0; }
    case " $(py_versions) " in *" $v "*) echo "Python $v" ;; *) echo "Python $v is not offered on this server. Choose one of: $(py_versions)" >&2; return 1 ;; esac
  fi
}
# Installs what a runtime needs, the first time an app uses it.
ensure_runtime() { # "Node.js 22" | "Python 3.12" | "Python"
  local v; v=$(rt_ver "$1")
  if [ "$(rt_kind "$1")" = node ]; then install_node "$v"; elif [ "$v" != system ]; then install_python "$v"; fi
}
python_bin() { local v; v=$(rt_ver "$1"); if [ "$v" = system ]; then echo python3; else echo "$PY_ROOT/$v/bin/python3"; fi; }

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

# Installs the latest release of a Node.js major version, checked against nodejs.org's SHA-256 list.
install_node() { # major
  local m=$1 base sums file want tmp got
  [ -x "$NODE_ROOT/$m/bin/node" ] && return 0
  base="https://nodejs.org/dist/latest-v$m.x"
  sums=$(curl -fsSL --max-time 30 "$base/SHASUMS256.txt")
  read -r want file < <(printf '%s\n' "$sums" | grep -E "node-v[0-9.]+-linux-x64\.tar\.xz$" | head -1)
  [ -n "${file:-}" ] || { echo "Node.js $m was not found on nodejs.org." >&2; return 1; }
  tmp=$(mktemp)
  curl -fsSL --proto =https --max-time 600 -o "$tmp" "$base/$file"
  got=$(sha256sum "$tmp" | cut -d' ' -f1)
  [ "$got" = "$want" ] || { rm -f -- "$tmp"; echo "The Node.js download didn't match its checksum." >&2; return 1; }
  install -d -m 755 "$NODE_ROOT/$m.new"
  tar -xJf "$tmp" -C "$NODE_ROOT/$m.new" --strip-components=1 --no-same-owner
  rm -f -- "$tmp"
  rm -rf "$NODE_ROOT/$m"; mv "$NODE_ROOT/$m.new" "$NODE_ROOT/$m"
  echo "Node.js $("$NODE_ROOT/$m/bin/node" --version) installed."
}

# PATH for an app of a runtime ("Node.js 22", "Python").
app_path() { # runtime folder
  case "$1" in
    Node.js*) echo "$NODE_ROOT/$(rt_ver "$1")/bin:/usr/local/bin:/usr/bin:/bin" ;;
    *) echo "$2/.venv/bin:/usr/local/bin:/usr/bin:/bin" ;;
  esac
}

write_unit() { # user name
  local u=$1 n=$2 f="$APPS/$1/$2" uid folder port runtime
  uid=$(id -u "$u"); folder=$(get "$f" folder); port=$(get "$f" port); runtime=$(get "$f" runtime)
  install -d -m 711 /var/lib/litepanel-apps "$RUN"
  { echo '#!/bin/bash'; echo "# Managed by litePanel: starts $u/$n."; printf 'exec bash -c %q\n' "$(get "$f" command)"; } > "$RUN/$u-$n.sh"
  chown "root:$u" "$RUN/$u-$n.sh"; chmod 750 "$RUN/$u-$n.sh"
  cat > "/etc/systemd/system/$(unit "$u" "$n").service" <<UNIT
# Managed by litePanel (Node.js and Python apps).
[Unit]
Description=litePanel app $u/$n
After=network.target

[Service]
User=$u
Group=$u
Slice=user-$uid.slice
WorkingDirectory=/home/$u/$folder
Environment=PORT=$port HOST=127.0.0.1 NODE_ENV=production HOME=/home/$u PATH=$(app_path "$runtime" "/home/$u/$folder")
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
# Managed by litePanel (Node.js and Python apps).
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
  used=$(cat "$APPS"/*/* 2>/dev/null | sed -n 's/^port=//p')
  for p in $(seq 20000 29999); do
    case " $(echo $used) " in *" $p "*) continue ;; esac
    ss -ltnH "sport = :$p" 2>/dev/null | grep -q . && continue
    echo "$p"; return 0
  done
  return 1
}

as_user() { runuser -u "$1" -- env HOME="/home/$1" "${@:2}"; }

# Installs the app's dependencies as the account (npm install / pip install).
install_deps() { # user name
  local u=$1 f="$APPS/$1/$2" dir runtime p
  dir="/home/$u/$(get "$f" folder)"; runtime=$(get "$f" runtime); p=$(app_path "$runtime" "$dir")
  case "$runtime" in
    Node.js*) [ -f "$dir/package.json" ] && ( cd "$dir" && as_user "$u" PATH="$p" npm install --no-audit --no-fund 2>&1 | tail -5 ) ;;
    *)
      [ -x "$dir/.venv/bin/python" ] || as_user "$u" "$(python_bin "$runtime")" -m venv "$dir/.venv"
      [ -f "$dir/requirements.txt" ] && ( cd "$dir" && as_user "$u" "$dir/.venv/bin/pip" install -q -r requirements.txt 2>&1 | tail -5 )
      ;;
  esac
  return 0
}

apps_of() { local f; for f in "$APPS/$1"/*; do [ -f "$f" ] && basename "$f"; done; return 0; }

remove_app() { # user name
  local u=$1 n=$2 f="$APPS/$1/$2" d
  d=$(get "$f" domain)
  systemctl disable --now "$(unit "$u" "$n")" >/dev/null 2>&1 || true
  rm -f "/etc/systemd/system/$(unit "$u" "$n").service" "$RUN/$u-$n.sh" "$f"
  systemctl daemon-reload
  if [ -n "$d" ]; then rm -f "$SNIPAPP/$d.conf"; nginx_render "$d" || true; fi
}
