# Shared by the Ruby app scripts.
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
RUBY_ROOT=/opt/litepanel/ruby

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

# "Ruby 3.4" / "Ruby (system)" / the old value "Ruby" -> the version.
rt_ver() { case "$1" in "Ruby (system)"|"Ruby") echo system ;; "Ruby "*) echo "${1#Ruby }" ;; *) echo system ;; esac; }
rt_name() { if [ "$1" = system ]; then echo "Ruby (system)"; else echo "Ruby $1"; fi; }
# Checks a choice against the versions the admin offers. Prints the normalised runtime.
check_runtime() { # "Ruby 3.4"
  local v; v=$(rt_ver "$1")
  case " $(ruby_versions) " in *" $v "*) rt_name "$v" ;; *) echo "Ruby $v is not offered on this server. Choose one of: $(ruby_versions)" >&2; return 1 ;; esac
}
# Installs what the runtime needs, the first time an app uses it.
ensure_runtime() { local v; v=$(rt_ver "$1"); if [ "$v" = system ]; then install_system_ruby; else install_ruby "$v"; fi; }
# PATH for an app of this runtime.
app_path() { if [ "$(rt_ver "$1")" = system ]; then echo "/usr/local/bin:/usr/bin:/bin"; else echo "$RUBY_ROOT/$(rt_ver "$1")/bin:/usr/local/bin:/usr/bin:/bin"; fi; } # runtime folder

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
  sync_path
}

# The system's CA bundle, so prebuilt rubies can reach rubygems.org over HTTPS.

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
  extra="Environment=RACK_ENV=production$( [ -n "$(ca_file)" ] && echo " SSL_CERT_FILE=$(ca_file)")"
  install -d -m 711 /var/lib/litepanel-apps "$RUN"
  { echo '#!/bin/bash'; echo "# Managed by litePanel: starts $u/$n."; printf 'exec bash -c %q\n' "$(get "$f" command)"; } > "$RUN/$u-$n.sh"
  chown "root:$u" "$RUN/$u-$n.sh"; chmod 750 "$RUN/$u-$n.sh"
  cat > "/etc/systemd/system/$(unit "$u" "$n").service" <<UNIT
# Managed by litePanel (Ruby apps).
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
# Managed by litePanel (Ruby apps).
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

# Installs the app's gems as the account (bundle install).
install_deps() { # user name
  local u=$1 f="$APPS/$1/$2" dir runtime p
  dir="/home/$u/$(get "$f" folder)"; runtime=$(get "$f" runtime); p=$(app_path "$runtime" "$dir")
  # Gems go to vendor/bundle in the app's folder; .bundle/config keeps that for bundle exec.
  [ -f "$dir/Gemfile" ] && ( cd "$dir" && as_user "$u" PATH="$p" SSL_CERT_FILE="$(ca_file)" bundle config set --local path vendor/bundle >/dev/null \
    && as_user "$u" PATH="$p" SSL_CERT_FILE="$(ca_file)" bundle install --quiet 2>&1 | tail -5 )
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
    case "$(get "$f" runtime)" in Ruby*) ;; *) continue ;; esac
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
