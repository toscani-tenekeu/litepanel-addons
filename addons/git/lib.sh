# Shared by the Git deploy addon scripts.
set -euo pipefail
cd /
REG="$LP_DATA_DIR/repos"   # repos/<user>__<domain>: key=value lines
get() { sed -n "s/^$2=//p" "$1" | head -1; }
reg_file() { echo "$REG/${1}__${2}"; }
key_of() { echo "/home/$1/.ssh/litepanel_deploy"; }
# git as the account, with its deploy key; a new host's key is accepted the first time.
git_as() { # user dir args...
  local u=$1 d=$2; shift 2
  runuser -u "$u" -- env HOME="/home/$u" GIT_TERMINAL_PROMPT=0 \
    GIT_SSH_COMMAND="ssh -i $(key_of "$u") -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -o BatchMode=yes" \
    git -C "$d" "$@"
}
ensure_key() { # user
  local u=$1 k; k=$(key_of "$u")
  runuser -u "$u" -- test -f "$k" && return 0
  runuser -u "$u" -- sh -c 'mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"' 
  runuser -u "$u" -- env HOME="/home/$u" ssh-keygen -q -t ed25519 -N '' -C "litepanel-deploy-$u@$(hostname -f 2>/dev/null || hostname)" -f "$k"
}
valid_url() { [[ "$1" =~ ^(https://[A-Za-z0-9.-]+(:[0-9]+)?/[A-Za-z0-9._~/-]+|[A-Za-z0-9._-]+@[A-Za-z0-9.-]+:[A-Za-z0-9._~/-]+)$ ]]; }
valid_branch() { [[ "$1" =~ ^[A-Za-z0-9._/-]{1,100}$ ]] && [[ "$1" != *..* ]] && [[ "$1" != -* ]]; }
# The repository's folder, inside the account's home (older records have none: the website folder).
folder_of() { local f; f=$(get "$(reg_file "$1" "$2")" folder); echo "${f:-sites/$2/public}"; }
dir_of() { echo "/home/$1/$(folder_of "$1" "$2")"; }
valid_folder() { [[ "$1" =~ ^[A-Za-z0-9._/-]{1,200}$ ]] && [[ "/$1/" != *"/../"* ]] && [[ "/$1/" != *"/./"* ]]; }
clean_folder() { local f=$1; f="${f#/}"; f="${f%/}"; echo "$f"; }
# Push-to-deploy webhooks: each repository has a random token (in the address) and a secret (signs the request).
rand_hex() { head -c "$1" /dev/urandom | od -An -tx1 | tr -d ' \n'; }
ensure_hook() { # registry file: adds a token and a secret when it has none
  [ -z "$(get "$1" token)" ] || [ -z "$(get "$1" secret)" ] || return 0
  sed -i '/^token=/d;/^secret=/d' "$1"
  printf 'token=%s\nsecret=%s\n' "$(rand_hex 24)" "$(rand_hex 32)" >> "$1"
}
as_user() { runuser -u "$1" -- env HOME="/home/$1" "${@:2}"; }

# Deploy steps: the "After each pull" commands, run as the account in the folder after each update.
DEPLOY="$LP_DATA_DIR/deploy"        # <user>__<domain>: the commands (root only)
LOGS="$LP_DATA_DIR/deploy-log"      # <user>__<domain>.log / .state (root only)
STEPS=/var/lib/litepanel-git/steps  # <user>__<domain>.sh: the commands as a script the account can read
deploy_unit() { echo "lp-deploy-$1-$2"; }
deploy_state() { cat "$LOGS/${1}__$2.state" 2>/dev/null | head -1 || true; }
set_deploy() { # user domain text ("-" or empty: none)
  local t=$3; [ "$t" = "-" ] && t=""
  install -d -m 700 "$DEPLOY"
  printf '%s\n' "$t" | tr -d '\r' > "$DEPLOY/${1}__$2"
  [ -n "$t" ] || : > "$DEPLOY/${1}__$2"
}

# Guesses the steps from the repository's files, read as the account: Laravel, Composer, Node.js, Python, Ruby.
detect_deploy() { # user dir
  ( as_user "$1" env --chdir="$2" python3 -I -c '
import json, os, re
out = []
if os.path.isfile("composer.json"):
    out.append("composer install --no-dev --no-interaction --prefer-dist --optimize-autoloader")
    if os.path.isfile("artisan"):
        out.append("[ -f .env ] || { cp .env.example .env && php artisan key:generate --force; }")
        out.append("php artisan migrate --force")
if os.path.isfile("requirements.txt"):
    out.append("[ -x .venv/bin/python ] || python3 -m venv .venv")
    out.append(".venv/bin/pip install -q -r requirements.txt")
    if os.path.isfile("manage.py"):
        out.append(".venv/bin/python manage.py migrate --noinput")
        st = "".join(open(p, errors="ignore").read() for p in [d + "/settings.py" for d in os.listdir(".") if os.path.isfile(d + "/settings.py")])
        if re.search(r"^STATIC_ROOT\s*=", st, re.M):
            out.append(".venv/bin/python manage.py collectstatic --noinput")
if os.path.isfile("Gemfile"):
    out.append("bundle config set --local path vendor/bundle")
    out.append("bundle install --quiet")
if os.path.isfile("package.json"):
    try:
        scripts = json.load(open("package.json")).get("scripts") or {}
    except Exception:
        scripts = {}
    inst = "npm ci" if os.path.isfile("package-lock.json") else "npm install"
    if "build" in scripts:
        line = inst + " --no-audit --no-fund && npm run build"
        out.append(("# " + line + "   (front-end assets, if you use them)") if os.path.isfile("artisan") else line)
    elif not os.path.isfile("artisan"):
        out.append(inst + " --omit=dev --no-audit --no-fund")
print("\n".join(out))
' 2>/dev/null ) || true
}

# Apps of the Node.js, Python and Ruby addons that run from this folder (or inside it, or around it).
APP_DATA="/var/lib/litepanel-addons/data/nodejs/apps /var/lib/litepanel-addons/data/python/apps /var/lib/litepanel-addons/data/ruby/apps /var/lib/litepanel-addons/data/runtimes/apps"
apps_in() { # user folder -> app names
  local u=$1 rf=$2 d f af
  for d in $APP_DATA; do
    for f in "$d/$u"/*; do
      [ -f "$f" ] || continue
      af=$(get "$f" folder)
      case "$af/" in "$rf/"*) basename "$f" ;; *) case "$rf/" in "$af/"*) basename "$f" ;; esac ;; esac
    done
  done
  return 0
}
# PHP workers (the PHP addon) that run from this folder, the same way.
PHPW_DATA=/var/lib/litepanel-addons/data/php/workers
phpworkers_in() { # user folder -> worker names
  local u=$1 rf=$2 f af
  for f in "$PHPW_DATA/$u"/*; do
    [ -f "$f" ] || continue
    af=$(get "$f" folder)
    case "$af/" in "$rf/"*) basename "$f" ;; *) case "$rf/" in "$af/"*) basename "$f" ;; esac ;; esac
  done
  return 0
}

# ---- PHP version: the one the project's composer.json asks for (require.php) ----
PHP_ADDON=/var/lib/litepanel-addons/installed/php
PHP_DATA=/var/lib/litepanel-addons/data/php
PHPBIN_DIR=/var/lib/litepanel-git/php   # <user>__<domain>/php: a link to the PHP binary of the deploy
php_constraint() { # dir -> the "php" requirement of composer.json, read as the account (empty: none)
  ( as_user "$1" env --chdir="$2" python3 -I -c '
import json
try:
    r = json.load(open("composer.json")).get("require") or {}
    v = r.get("php")
    print(v.strip() if isinstance(v, str) else "")
except Exception:
    print("")
' 2>/dev/null | head -1 ) || true
}
php_bin() { # version -> its command-line binary ("" when not installed)
  local v=$1
  if [ -x "/usr/bin/php$v" ]; then echo "/usr/bin/php$v"; return; fi
  # one PHP only (AlmaLinux, Rocky): the "php" command, when it is that version
  local b; b=$(command -v php 2>/dev/null || true)
  [ -n "$b" ] && [ "$("$b" -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;' 2>/dev/null)" = "$v" ] && echo "$b"
  return 0
}
php_full() { "$1" -r 'echo PHP_VERSION;' 2>/dev/null | head -c 40; }
php_ok() { python3 -I "$LP_ADDON_DIR/phpreq.py" check "$1" "$2" >/dev/null 2>&1; } # constraint version
# The php addon's settings (as LP_SETTING_* variables), so that its own scripts run as from the PHP page.
php_settings() {
  [ -f /var/lib/litepanel-addons/state/php.json ] || return 0
  python3 -I -c '
import json, sys
s = json.load(open("/var/lib/litepanel-addons/state/php.json")).get("settings") or {}
for k, v in s.items():
    if isinstance(v, bool): v = int(v)
    elif isinstance(v, float) and v == int(v): v = int(v)
    print("LP_SETTING_%s=%s" % (k.upper(), v))
' 2>/dev/null || true
}
# Moves one website to PHP version $3 with the php addon's own page script (nginx, PHP-FPM, the account PATH).
php_switch() { # user domain version
  local -a envs=()
  mapfile -t envs < <(php_settings)
  env "${envs[@]}" LP_ADDON_DIR="$PHP_ADDON" LP_DATA_DIR="$PHP_DATA" LP_FAMILY="${LP_FAMILY:-}" \
    LP_USER="$1" LP_ROW_ID="$2" LP_DOMAINS="$2" LP_INPUT_VERSION="$3" /bin/bash "$PHP_ADDON/pages/set.sh" 2>&1
}
# Picks the PHP the deploy uses, writes what it did to the log (stdout). Sets PHPV and links its binary.
# Returns 1 when the project needs a PHP that is not installed.
choose_php() { # user domain dir
  local u=$1 d=$2 dir=$3 con cur sys="" bin full v cand="" c best="" bestfull="" onsite=0 offered=""
  PHPV=""
  if [ -f "$PHP_ADDON/lib.sh" ]; then
    sys=$(. "$PHP_ADDON/lib.sh" >/dev/null 2>&1; system_version 2>/dev/null) || sys=""
    cur=$(awk -v d="$d" '$1 == d {print $3; exit}' "$PHP_DATA/domains" 2>/dev/null || true)
    cur=${cur:-$sys}
  fi
  [ -n "$cur" ] || cur=$("$(command -v php || echo /usr/bin/php)" -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;' 2>/dev/null || true)
  [ -n "$cur" ] || { echo "== PHP: not installed"; return 0; }
  case "$(folder_of "$u" "$d")/" in "sites/$d/"*) onsite=1 ;; esac
  con=$(php_constraint "$u" "$dir")
  bin=$(php_bin "$cur"); full=""; [ -n "$bin" ] && full=$(php_full "$bin")
  if [ -z "$con" ]; then
    PHPV=$cur
  elif [ -n "$full" ] && php_ok "$con" "$full"; then
    PHPV=$cur
    echo "== PHP $cur ($full) meets $con"
  else
    # The lowest installed version that meets it: the server's own and the ones the php addon offers.
    offered=$(. "$PHP_ADDON/lib.sh" >/dev/null 2>&1; LP_SETTING_PHP_VERSIONS=$(php_settings | sed -n 's/^LP_SETTING_PHP_VERSIONS=//p'); offered 2>/dev/null) || offered=""
    for v in $(ls /usr/bin 2>/dev/null | sed -n 's/^php\([0-9]\.[0-9]\{1,2\}\)$/\1/p' | sort -V); do cand="$cand $v"; done
    [ -n "$cand" ] || cand=" $cur"
    for v in $cand; do
      [ "$v" = "$cur" ] && continue
      [ "$v" = "$sys" ] || case " $offered " in *" $v "*) ;; *) continue ;; esac
      [ -x "/usr/sbin/php-fpm$v" ] || continue
      c=$(php_bin "$v"); [ -n "$c" ] || continue
      full=$(php_full "$c")
      if php_ok "$con" "$full"; then best=$v; bestfull=$full; break; fi
    done
    if [ -z "$best" ]; then
      echo "== PHP ${cur} does not meet $con, and no other installed PHP version does. Installed: $(echo $cand | tr ' ' ',' | sed 's/,/, /g'). An admin must install a PHP version that meets $con (PHP addon: add it to \"Other PHP versions\" and pick it for one website), then deploy again."
      return 1
    fi
    if [ $onsite = 1 ] && [ -f "$PHP_ADDON/pages/set.sh" ]; then
      if out=$(php_switch "$u" "$d" "$best"); then
        echo "== PHP $cur does not meet $con: switched this website to PHP $best ($bestfull)"
      else
        echo "$out" | tail -3
        echo "== PHP $cur does not meet $con, and the switch to PHP $best failed."
        return 1
      fi
    else
      echo "== PHP $cur does not meet $con: the deploy steps use PHP $best ($bestfull); the website's PHP version is unchanged"
    fi
    PHPV=$best
  fi
  bin=$(php_bin "$PHPV")
  if [ -n "$bin" ]; then
    install -d -m 755 "$PHPBIN_DIR/${u}__$d"
    ln -sfn "$bin" "$PHPBIN_DIR/${u}__$d/php"
    echo "== PHP for the deploy steps: $PHPV ($(php_full "$bin"))"
  fi
  return 0
}

# Fetches and moves the folder to the branch's last commit, as the account. Prints the commit.
pull() { # user domain
  local u=$1 d=$2 dir b
  dir=$(dir_of "$u" "$d"); b=$(get "$(reg_file "$u" "$d")" branch)
  local out
  # An explicit refspec: a clone made for another branch only tracks that one.
  if ! out=$(git_as "$u" "$dir" fetch --quiet origin "+refs/heads/$b:refs/remotes/origin/$b" 2>&1); then
    echo "$out" | tail -3; echo "Could not fetch the branch $b: $(echo "$out" | head -1)"; return 1
  fi
  if ! out=$(git_as "$u" "$dir" reset --quiet --hard "origin/$b" 2>&1); then
    echo "$out" | tail -3; echo "Could not move the folder to the branch $b."; return 1
  fi
  git_as "$u" "$dir" log -1 --format='%h %s' 2>/dev/null
}

# Pulls, runs the deploy steps as the account (in a transient unit, with the app's variables when an app
# runs from the folder), then restarts those apps. Runs itself in a transient unit (deploy.sh).
# With "auto", does nothing when the branch has no new commit.
run_deploy() { # user domain [auto]
  local u=$1 d=$2 mode=${3:-} dir b uid log st rc=0 n envf="" p
  dir=$(dir_of "$u" "$d"); b=$(get "$(reg_file "$u" "$d")" branch); uid=$(id -u "$u")
  if [ "$mode" = auto ]; then
    git_as "$u" "$dir" fetch --quiet origin "+refs/heads/$b:refs/remotes/origin/$b" >/dev/null 2>&1 || return 1
    [ "$(git_as "$u" "$dir" rev-parse HEAD 2>/dev/null)" != "$(git_as "$u" "$dir" rev-parse "origin/$b" 2>/dev/null)" ] || return 0
  fi
  install -d -m 700 "$LOGS"
  log="$LOGS/${u}__$d.log"; st="$LOGS/${u}__$d.state"
  echo running > "$st"
  echo "== $(date '+%F %T') update of $d from $b" > "$log"
  pull "$u" "$d" >> "$log" 2>&1 || rc=1
  PHPV=""
  if [ $rc = 0 ]; then
    rm -rf -- "${PHPBIN_DIR:?}/${u}__$d"
    choose_php "$u" "$d" "$dir" >> "$log" 2>&1 || rc=1
  fi
  if [ $rc = 0 ] && [ -s "$DEPLOY/${u}__$d" ] && grep -qv '^[[:space:]]*\(#.*\)\?$' "$DEPLOY/${u}__$d"; then
    install -d -m 711 /var/lib/litepanel-git "$STEPS"
    { echo '#!/bin/bash'; echo "# Managed by litePanel: deploy steps of $d."; echo 'set -eo pipefail'
      while IFS= read -r line; do
        [[ "$line" =~ ^[[:space:]]*(#.*)?$ ]] && continue
        printf 'printf "\\n> %%s\\n" %q\n%s\n' "$line" "$line"
      done < "$DEPLOY/${u}__$d"; } > "$STEPS/${u}__$d.sh.new"
    chown "root:$u" "$STEPS/${u}__$d.sh.new"; chmod 750 "$STEPS/${u}__$d.sh.new"; mv -f "$STEPS/${u}__$d.sh.new" "$STEPS/${u}__$d.sh"
    for n in $(apps_in "$u" "$(folder_of "$u" "$d")"); do
      [ -f "/var/lib/litepanel-apps/env/$u-$n.env" ] && { envf="/var/lib/litepanel-apps/env/$u-$n.env"; break; }
    done
    # The account's PATH (its PHP version, Node.js, Python...), with the folder's virtual environment first.
    # PHP: the version chosen above comes first, so that composer and artisan run with it.
    p="$dir/.venv/bin:${PHPV:+$PHPBIN_DIR/${u}__$d:}$(cat "/etc/litepanel/path/$u" 2>/dev/null || true):/usr/local/bin:/usr/bin:/bin"
    systemd-run --quiet --wait --collect --uid="$u" --gid="$u" \
      -p Slice="user-$uid.slice" -p WorkingDirectory="$dir" ${envf:+-p EnvironmentFile=-"$envf"} \
      -p StandardOutput=append:"$log" -p StandardError=append:"$log" -p RuntimeMaxSec=1800 \
      -p NoNewPrivileges=yes -p PrivateTmp=yes -p ProtectSystem=full -p Nice=10 \
      -E HOME="/home/$u" -E PATH="$p" -E LANG=C.UTF-8 -E CI=1 -E COMPOSER_NO_INTERACTION=1 \
      /bin/bash "$STEPS/${u}__$d.sh" || rc=$?
  fi
  if [ $rc = 0 ]; then
    for n in $(apps_in "$u" "$(folder_of "$u" "$d")"); do
      if systemctl is-enabled -q "lp-app-$u-$n" 2>/dev/null; then
        systemctl restart "lp-app-$u-$n" && echo "== app $n restarted" >> "$log"
      fi
    done
    for n in $(phpworkers_in "$u" "$(folder_of "$u" "$d")"); do
      if systemctl is-enabled -q "lp-phpworker-$u-$n" 2>/dev/null; then
        systemctl restart "lp-phpworker-$u-$n" && echo "== worker $n restarted" >> "$log"
      fi
    done
    echo "== $(date '+%F %T') done" >> "$log"
    echo ok > "$st"
  else
    echo "== $(date '+%F %T') failed (exit code $rc); apps were not restarted" >> "$log"
    echo failed > "$st"
  fi
}

start_deploy() { # user domain [auto]
  local u=$1 d=$2 du
  du=$(deploy_unit "$u" "$d")
  if systemctl is-active -q "$du"; then echo "An update of $d is already running." >&2; return 1; fi
  systemctl reset-failed "$du" >/dev/null 2>&1 || true
  [ "${3:-}" = auto ] || { install -d -m 700 "$LOGS"; echo running > "$LOGS/${u}__$d.state"; }
  systemd-run --quiet --collect --no-block --unit="$du" -p Description="litePanel: Git deploy of $d" -p Nice=10 \
    -E LP_ADDON_DIR="$LP_ADDON_DIR" -E LP_DATA_DIR="$LP_DATA_DIR" -E LP_FAMILY="${LP_FAMILY:-}" \
    /bin/bash "$LP_ADDON_DIR/deploy.sh" "$u" "$d" ${3:-}
}
wait_deploy() { # user domain seconds -> ok / failed / running
  local i
  for ((i = 0; i < $3; i++)); do systemctl is-active -q "$(deploy_unit "$1" "$2")" || break; sleep 1; done
  sleep 0.3
  deploy_state "$1" "$2"
}
deploy_word() { # user domain state
  case "$3" in
    ok) echo "Updated $2 to: $(git_as "$1" "$(dir_of "$1" "$2")" log -1 --format='%h %s' 2>/dev/null)"
        local a; a=$( { apps_in "$1" "$(folder_of "$1" "$2")"; phpworkers_in "$1" "$(folder_of "$1" "$2")"; } | tr '\n' ' '); [ -z "$a" ] || echo "Restarted: $a" ;;
    failed) echo "The update of $2 failed. Deploy log shows why."; tail -8 "$LOGS/${1}__$2.log" 2>/dev/null | sed "s/\x1b\[[0-9;?]*[A-Za-z]//g" || true ;;
    *) echo "Still updating $2; the list shows when it is done. Deploy log shows the progress." ;;
  esac
}
