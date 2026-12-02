# Shared by the Node.js app scripts.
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
NODE_ROOT=/opt/litepanel/node

node_versions() { local v="${LP_SETTING_NODE_VERSIONS:-24 26 22}"; echo "$v" | tr -cs '0-9' ' '; }
default_node() { set -- $(node_versions); echo "${1:-24}"; }

# "Node.js 22" or the old value "Node.js" -> the major version.
rt_ver() { case "$1" in "Node.js "*) echo "${1#Node.js }" ;; *) default_node ;; esac; }
rt_name() { echo "Node.js $1"; }
# Checks a choice against the versions the admin offers. Prints the normalised runtime.
check_runtime() { # "Node.js 22"
  local v; v=$(rt_ver "$1")
  case " $(node_versions) " in *" $v "*) echo "Node.js $v" ;; *) echo "Node.js $v is not offered on this server. Choose one of: $(node_versions)" >&2; return 1 ;; esac
}
# Installs what the runtime needs, the first time an app uses it.
ensure_runtime() { install_node "$(rt_ver "$1")"; }
# PATH for an app of this runtime.
app_path() { echo "$NODE_ROOT/$(rt_ver "$1")/bin:/usr/local/bin:/usr/bin:/bin"; } # runtime folder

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
  rm -rf "${NODE_ROOT:?}/${m:?}"; mv "$NODE_ROOT/$m.new" "$NODE_ROOT/$m"
  echo "Node.js $("$NODE_ROOT/$m/bin/node" --version) installed."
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
# Managed by litePanel (Node.js apps).
[Unit]
Description=litePanel app $u/$n
After=network.target

[Service]
User=$u
Group=$u
Slice=user-$uid.slice
WorkingDirectory=/home/$u/$folder
Environment=PORT=$port HOST=127.0.0.1 NODE_ENV=production HOME=/home/$u PATH=$(app_path "$runtime" "/home/$u/$folder")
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
# Managed by litePanel (Node.js apps).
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

# Installs the app's packages as the account (npm install).
install_deps() { # user name
  local u=$1 f="$APPS/$1/$2" dir runtime p
  dir="/home/$u/$(get "$f" folder)"; runtime=$(get "$f" runtime); p=$(app_path "$runtime" "$dir")
  [ -f "$dir/package.json" ] && ( cd "$dir" && as_user "$u" PATH="$p" npm install --no-audit --no-fund 2>&1 | tail -5 )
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
    case "$(get "$f" runtime)" in Node.js*) ;; *) continue ;; esac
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
