# Shared by the "Node.js, Python and Ruby apps" addon scripts.
set -euo pipefail
cd /
NODE_ROOT=/opt/litepanel/node
PY_ROOT=/opt/litepanel/python
RUBY_ROOT=/opt/litepanel/ruby
APPS="$LP_DATA_DIR/apps"        # apps/<user>/<name>: key=value lines
RUN=/var/lib/litepanel-apps/run  # <user>-<name>.sh: the start script, readable by that account only
SNIPAPP=/etc/nginx/litepanel/app
NGINX_DIR=/var/lib/litepanel-addons/installed/nginx
NGINX_DATA=/var/lib/litepanel-addons/data/nginx

node_versions() { local v="${LP_SETTING_NODE_VERSIONS:-24 26 22}"; echo "$v" | tr -cs '0-9' ' '; }
default_node() { set -- $(node_versions); echo "${1:-24}"; }
py_versions() { local v="${LP_SETTING_PYTHON_VERSIONS:-3.13 3.14 3.12}"; echo "$v" | tr -cs '0-9.' ' '; }
default_py() { set -- $(py_versions); echo "${1:-3.13}"; }
# "system" is the distribution's Ruby; the others are prebuilt rubies.
# The prebuilt rubies are built on Ubuntu 24.04 and need glibc 2.39 or later (Ubuntu 24.04+,
# Debian 13, EL 10); older systems are offered the system Ruby only.
prebuilt_ruby_ok() { local g; g=$(getconf GNU_LIBC_VERSION 2>/dev/null | cut -d' ' -f2); [ -n "$g" ] && [ "$(printf '%s\n2.39\n' "$g" | sort -V | head -1)" = 2.39 ]; }
ruby_versions() {
  local v="${LP_SETTING_RUBY_VERSIONS:-system 4.0 3.4 3.3}" t out="" pre=1
  prebuilt_ruby_ok || pre=0
  for t in $(echo "$v" | tr -cs 'a-z0-9.' ' '); do
    [ "$t" = system ] && { out="$out$t "; continue; }
    [[ "$t" =~ ^[0-9]\.[0-9]{1,2}$ ]] && [ $pre = 1 ] && out="$out$t "
  done
  echo "${out:-system }"
}
default_ruby() { set -- $(ruby_versions); echo "${1:-system}"; }

# "Node.js 22" / "Python 3.12" / "Ruby 3.4" / "Ruby (system)" / old values "Node.js" and "Python" -> kind and version.
rt_kind() { case "$1" in Node.js*) echo node ;; Ruby*) echo ruby ;; *) echo python ;; esac; }
rt_ver() {
  case "$1" in
    "Node.js") default_node ;; "Node.js "*) echo "${1#Node.js }" ;;
    "Python") echo system ;; "Python "*) echo "${1#Python }" ;;
    "Ruby"|"Ruby (system)") echo system ;; "Ruby "*) echo "${1#Ruby }" ;;
  esac
}
# How the runtime is shown and stored: "Ruby (system)" for the distribution's Ruby.
rt_name() { # kind version
  case "$1:$2" in node:*) echo "Node.js $2" ;; ruby:system) echo "Ruby (system)" ;; ruby:*) echo "Ruby $2" ;; python:system) echo "Python" ;; *) echo "Python $2" ;; esac
}
# Checks a choice against the versions the admin offers. Prints the normalised runtime.
check_runtime() { # "Node.js 22"
  local k v; k=$(rt_kind "$1"); v=$(rt_ver "$1")
  if [ "$k" = node ]; then
    case " $(node_versions) " in *" $v "*) echo "Node.js $v" ;; *) echo "Node.js $v is not offered on this server. Choose one of: $(node_versions)" >&2; return 1 ;; esac
  elif [ "$k" = ruby ]; then
    case " $(ruby_versions) " in *" $v "*) rt_name ruby "$v" ;; *) echo "Ruby $v is not offered on this server. Choose one of: $(ruby_versions)" >&2; return 1 ;; esac
  else
    [ "$v" = system ] && { echo "Python"; return 0; }
    case " $(py_versions) " in *" $v "*) echo "Python $v" ;; *) echo "Python $v is not offered on this server. Choose one of: $(py_versions)" >&2; return 1 ;; esac
  fi
}
# Installs what a runtime needs, the first time an app uses it.
ensure_runtime() { # "Node.js 22" | "Python 3.12" | "Python"
  local v; v=$(rt_ver "$1")
  case "$(rt_kind "$1"):$v" in
    node:*) install_node "$v" ;;
    ruby:system) install_system_ruby ;;
    ruby:*) install_ruby "$v" ;;
    python:system) ;;
    *) install_python "$v" ;;
  esac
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

# The distribution's Ruby, with Bundler and what native gems need to build.
install_system_ruby() {
  command -v ruby >/dev/null && command -v bundle >/dev/null && command -v gcc >/dev/null && command -v make >/dev/null && return 0
  if [ "$LP_FAMILY" = rhel ]; then
    # EL 9 ships Ruby 3.0 by default; its ruby:3.3 module stream is newer (EL 10 has no streams).
    dnf -y -q module enable ruby:3.3 >/dev/null 2>&1 || true
    dnf install -y -q ruby ruby-devel rubygem-bundler gcc gcc-c++ make redhat-rpm-config >/dev/null
  else
    DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 apt-get install -y -qq ruby-full bundler build-essential >/dev/null
  fi
  echo "Ruby $(ruby -e 'print RUBY_VERSION') (system) installed."
}

# Installs a Ruby version from rv-ruby (the relocatable rubies rv uses, built by the Bundler
# maintainers), the newest patch release of that minor version, checked against its SHA-256.
install_ruby() { # 3.4
  local v=$1 arch meta url want tmp got
  [[ "$v" =~ ^[0-9]\.[0-9]{1,2}$ ]] || { echo "Unknown Ruby version." >&2; return 1; }
  [ -x "$RUBY_ROOT/$v/bin/ruby" ] && return 0
  case "$(uname -m)" in x86_64) arch=x86_64_linux ;; aarch64) arch=arm64_linux ;; *) echo "No prebuilt Ruby for this processor." >&2; return 1 ;; esac
  # Native gems are compiled when they are installed.
  if [ "$LP_FAMILY" = rhel ]; then
    command -v gcc >/dev/null && command -v make >/dev/null || dnf install -y -q gcc gcc-c++ make >/dev/null
  else
    command -v gcc >/dev/null && command -v make >/dev/null || DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 apt-get install -y -qq build-essential >/dev/null
  fi
  meta=$(curl -fsSL --max-time 60 https://api.github.com/repos/spinel-coop/rv-ruby/releases/tags/rubies)
  read -r url want < <(printf '%s' "$meta" | python3 -c '
import json, re, sys
v, arch = sys.argv[1], sys.argv[2]
best = None
for a in json.load(sys.stdin)["assets"]:
    m = re.fullmatch(r"ruby-" + re.escape(v) + r"\.([0-9]+)\." + arch + r"\.tar\.gz", a["name"])
    if m and a.get("digest") and (best is None or int(m.group(1)) > best[0]):
        best = (int(m.group(1)), a["browser_download_url"], a["digest"].removeprefix("sha256:"))
if best: print(best[1], best[2])' "$v" "$arch")
  [ -n "${url:-}" ] && [ -n "${want:-}" ] || { echo "Ruby $v was not found in the prebuilt releases." >&2; return 1; }
  tmp=$(mktemp)
  curl -fsSL --proto =https --max-time 600 -o "$tmp" "$url"
  got=$(sha256sum "$tmp" | cut -d' ' -f1)
  [ "$got" = "$want" ] || { rm -f -- "$tmp"; echo "The Ruby download didn't match its checksum." >&2; return 1; }
  install -d -m 755 "$RUBY_ROOT" "$RUBY_ROOT/$v.new"
  # The archive holds rv-ruby@<version>/<version>/{bin,lib,...}.
  tar -xzf "$tmp" -C "$RUBY_ROOT/$v.new" --strip-components=2 --no-same-owner
  rm -f -- "$tmp"
  [ -x "$RUBY_ROOT/$v.new/bin/ruby" ] || { rm -rf -- "${RUBY_ROOT:?}/${v:?}.new"; echo "The Ruby download had an unexpected layout." >&2; return 1; }
  "$RUBY_ROOT/$v.new/bin/ruby" -e 'exit 0' 2>/dev/null || { rm -rf -- "${RUBY_ROOT:?}/${v:?}.new"; echo "Ruby $v does not run on this system (it needs glibc 2.39 or later)." >&2; return 1; }
  chmod -R go+rX "$RUBY_ROOT/$v.new"
  rm -rf -- "${RUBY_ROOT:?}/${v:?}"; mv "$RUBY_ROOT/$v.new" "$RUBY_ROOT/$v"
  echo "Ruby $("$RUBY_ROOT/$v/bin/ruby" -e 'print RUBY_VERSION') installed."
}

# The system's CA bundle, so prebuilt rubies can reach rubygems.org over HTTPS.
ca_file() { local f; for f in /etc/ssl/certs/ca-certificates.crt /etc/pki/tls/certs/ca-bundle.crt; do [ -f "$f" ] && { echo "$f"; return 0; }; done; return 0; }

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

# PATH for an app of a runtime ("Node.js 22", "Python", "Ruby 3.4").
app_path() { # runtime folder
  case "$1" in
    Node.js*) echo "$NODE_ROOT/$(rt_ver "$1")/bin:/usr/local/bin:/usr/bin:/bin" ;;
    Ruby*) if [ "$(rt_ver "$1")" = system ]; then echo "/usr/local/bin:/usr/bin:/bin"; else echo "$RUBY_ROOT/$(rt_ver "$1")/bin:/usr/local/bin:/usr/bin:/bin"; fi ;;
    *) echo "$2/.venv/bin:/usr/local/bin:/usr/bin:/bin" ;;
  esac
}

write_unit() { # user name
  local u=$1 n=$2 f="$APPS/$1/$2" uid folder port runtime extra=""
  uid=$(id -u "$u"); folder=$(get "$f" folder); port=$(get "$f" port); runtime=$(get "$f" runtime)
  case "$runtime" in Ruby*) extra="Environment=RACK_ENV=production$( [ -n "$(ca_file)" ] && echo " SSL_CERT_FILE=$(ca_file)")" ;; esac
  install -d -m 711 /var/lib/litepanel-apps "$RUN"
  { echo '#!/bin/bash'; echo "# Managed by litePanel: starts $u/$n."; printf 'exec bash -c %q\n' "$(get "$f" command)"; } > "$RUN/$u-$n.sh"
  chown "root:$u" "$RUN/$u-$n.sh"; chmod 750 "$RUN/$u-$n.sh"
  cat > "/etc/systemd/system/$(unit "$u" "$n").service" <<UNIT
# Managed by litePanel (Node.js, Python and Ruby apps).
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

# Installs the app's dependencies as the account (npm install / pip install / bundle install).
install_deps() { # user name
  local u=$1 f="$APPS/$1/$2" dir runtime p
  dir="/home/$u/$(get "$f" folder)"; runtime=$(get "$f" runtime); p=$(app_path "$runtime" "$dir")
  case "$runtime" in
    Node.js*) [ -f "$dir/package.json" ] && ( cd "$dir" && as_user "$u" PATH="$p" npm install --no-audit --no-fund 2>&1 | tail -5 ) ;;
    Ruby*)
      # Gems go to vendor/bundle in the app's folder; .bundle/config keeps that for bundle exec.
      [ -f "$dir/Gemfile" ] && ( cd "$dir" && as_user "$u" PATH="$p" SSL_CERT_FILE="$(ca_file)" bundle config set --local path vendor/bundle >/dev/null \
        && as_user "$u" PATH="$p" SSL_CERT_FILE="$(ca_file)" bundle install --quiet 2>&1 | tail -5 ) ;;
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
