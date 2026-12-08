# Shared by the Node.js app scripts.
set -euo pipefail
cd /
LANG_TITLE="Node.js apps"
RT_PREFIX="Node.js"
. "$LP_ADDON_DIR/apps.sh"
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

list_runtime() { if [ "$1" = "Node.js" ]; then echo "Node.js $(default_node)"; else echo "$1"; fi; }
unit_env() { echo "Environment=NODE_ENV=production"; }
# Installs run without NODE_ENV=production: a build needs the development packages.
unit_env_args() { :; }

# Shell lines that install the app's packages (run as the account in its folder).
deps_steps() { # user name
  local dir; dir="/home/$1/$(get "$APPS/$1/$2" folder)"
  as_user "$1" test -f "$dir/package.json" || return 0
  if as_user "$1" test -f "$dir/package-lock.json"; then echo "npm ci --no-audit --no-fund"; else echo "npm install --no-audit --no-fund"; fi
}

# Next.js: build + npm start; a "build" script: npm run build; start: the "start" script, else main/server.js/app.js/index.js.
detect_app() { # user (in the app folder)
  as_user "$1" python3 -I -c '
import json, os
start = build = ""
try:
    pkg = json.load(open("package.json"))
except Exception:
    pkg = None
if isinstance(pkg, dict):
    scripts = pkg.get("scripts") or {}
    deps = dict(pkg.get("devDependencies") or {}, **(pkg.get("dependencies") or {}))
    if "build" in scripts:
        build = "npm run build"
    if "start" in scripts:
        start = "npm start"
    elif "next" in deps:
        start = "npx next start"
    else:
        for m in [pkg.get("main") or "", "server.js", "app.js", "index.js"]:
            if m and os.path.isfile(m):
                start = "node " + m
                break
print(start + "\x1f" + build + "\x1f")
' 2>/dev/null
}

write_starter() { # user dir
as_user "$1" tee "$2/package.json" >/dev/null <<'JSON'
{ "name": "app", "private": true, "scripts": { "start": "node server.js" } }
JSON
as_user "$1" tee "$2/server.js" >/dev/null <<'JS'
// A starter app from litePanel. Replace it with your own; listen on the PORT variable.
const http = require('http')
http.createServer((req, res) => {
  res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' })
  res.end('<!doctype html><title>It works</title><h1>Your Node.js app is running</h1><p>Edit server.js, then restart the app from litePanel.</p>')
}).listen(process.env.PORT, '127.0.0.1')
JS
}
default_command() { echo "npm start"; }
# Native modules are tied to one Node.js.
reset_packages() { as_user "$1" rm -rf -- "${2:?}/node_modules"; }
