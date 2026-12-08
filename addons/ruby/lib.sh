# Shared by the Ruby app scripts.
set -euo pipefail
cd /
LANG_TITLE="Ruby apps"
RT_PREFIX="Ruby"
. "$LP_ADDON_DIR/apps.sh"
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

list_runtime() { if [ "$1" = "Ruby (system)" ]; then echo "Ruby $(ruby -e 'print RUBY_VERSION.split(".")[0, 2].join(".")' 2>/dev/null) (system)"; else echo "$1"; fi; }
# The system's CA bundle, so prebuilt rubies can reach rubygems.org over HTTPS.
ca_file() { local f; for f in /etc/ssl/certs/ca-certificates.crt /etc/pki/tls/certs/ca-bundle.crt; do [ -f "$f" ] && { echo "$f"; return 0; }; done; return 0; }
unit_env() { echo "Environment=RACK_ENV=production RAILS_ENV=production$( [ -n "$(ca_file)" ] && echo " SSL_CERT_FILE=$(ca_file)")"; }
unit_env_args() { echo "-E RACK_ENV=production -E RAILS_ENV=production$( [ -n "$(ca_file)" ] && echo " -E SSL_CERT_FILE=$(ca_file)")"; }

# Shell lines that install the app's gems in vendor/bundle (run as the account in its folder).
deps_steps() { # user name
  local dir; dir="/home/$1/$(get "$APPS/$1/$2" folder)"
  as_user "$1" test -f "$dir/Gemfile" || return 0
  echo "bundle config set --local path vendor/bundle"
  echo "bundle install --quiet"
}

# Rails: rails server; a config.ru: puma; else ruby app.rb.
detect_app() { # user (in the app folder)
  local start=""
  if as_user "$1" grep -qE "^[[:space:]]*gem ['\"]rails['\"]" Gemfile 2>/dev/null; then
    start='bundle exec rails server -b 127.0.0.1 -p $PORT'
  elif as_user "$1" test -f config.ru; then
    start='bundle exec puma -b tcp://127.0.0.1:$PORT'
  elif as_user "$1" test -f app.rb; then
    start="ruby app.rb"
  fi
  printf '%s\x1f\x1f\n' "$start"
}

write_starter() { # user dir
as_user "$1" tee "$2/Gemfile" >/dev/null <<'GEMS'
# A starter app from litePanel. Add your gems here, then use Install and build.
source "https://rubygems.org"
gem "rack"
gem "puma"
GEMS
as_user "$1" tee "$2/config.ru" >/dev/null <<'RB'
# A starter app from litePanel. Replace it with your own (Rack, Sinatra, Rails...).
run ->(env) {
  [200, { "content-type" => "text/html; charset=utf-8" },
   ["<!doctype html><title>It works</title><h1>Your Ruby app is running</h1><p>Edit config.ru, then restart the app from litePanel.</p>"]]
}
RB
}
default_command() { echo 'bundle exec puma -b tcp://127.0.0.1:$PORT'; }
# Built gems are tied to one Ruby.
reset_packages() { as_user "$1" rm -rf -- "${2:?}/vendor/bundle"; }
