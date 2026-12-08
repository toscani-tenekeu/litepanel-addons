#!/bin/bash
# Root scripts must not follow links an account put in its home. Creates and removes users and
# writes to /var/log/nginx/litepanel: run it as root on a throwaway machine only.
#   sudo LP_DISPOSABLE=1 bash tests/home-safety.sh
set -u
[ "$(id -u)" = 0 ] && [ "${LP_DISPOSABLE:-}" = 1 ] || { echo "Run as root on a throwaway machine, with LP_DISPOSABLE=1." >&2; exit 2; }
REPO=$(cd "$(dirname "$0")/.." && pwd)
u="lpt$((RANDOM % 90000 + 10000))"
t=$(mktemp -d); chmod 755 "$t"
useradd -m -s /usr/sbin/nologin "$u" || exit 2
h="/home/$u"; chmod 711 "$h"
log="/var/log/nginx/litepanel"
trap 'userdel -r "$u" >/dev/null 2>&1; rm -rf -- "${t:?}"; rm -f -- "$log/lp.test.access.log"' EXIT
# The addons are read by the account too (as_user commands), so give them a readable copy.
cp -r "$REPO/addons" "$t/addons"; chmod -R a+rX "$t/addons"
mkdir -p "$t/bin" "$t/data" "$t/out"
fails=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fails=$((fails + 1)); }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else bad "$name"; echo "     $*"; fi; }

# A folder that stands for a system directory: root's, readable by all, writable by root only.
victim="$t/victim"
reset_victim() {
  rm -rf -- "${victim:?}"; mkdir -m 755 "$victim" "$victim/public"
  echo "root only" > "$victim/secret"; chmod 600 "$victim/secret"
  cp "$victim/secret" "$victim/authorized_keys"
}
state() { find "$victim" -printf '%P %u %g %m %s\n' | sort; }
untouched() { local name=$1; if [ "$(state)" = "$before" ]; then ok "$name"; else bad "$name"; state; fi; }
clean_home() { find "$h" -mindepth 1 -delete; }
plant() { reset_victim; clean_home; before=$(state); mkdir -p "$(dirname "$h/$2")"; chown -R "$u:$u" "$h"; chmod 711 "$h"; ln -s "$1" "$h/$2"; chown -h "$u:$u" "$h/$2"; }

lib() { # addon, then a command to run with its lib.sh loaded
  local a=$1; shift
  LP_ADDON_DIR="$t/addons/$a" LP_DATA_DIR="$t/data" LP_FAMILY=debian bash -c '. "$LP_ADDON_DIR/lib.sh"; set +e; '"$*"
}
page() { # addon, script, extra environment...
  local a=$1 s=$2; shift 2
  env LP_ADDON_DIR="$t/addons/$a" LP_DATA_DIR="$t/data" LP_FAMILY=debian LP_USER="$u" LP_ROW_ID="$u" "$@" bash "$t/addons/$a/$s"
}

# ---- website folders (nginx)
clean_home
lib nginx "make_site_dir lp.test $u domain" >/dev/null
check "site folders are created with their modes" test "$(stat -c '%U %a' "$h/sites" "$h/sites/lp.test" "$h/sites/lp.test/public" | tr '\n' ,)" = "$u 711,$u 755,$u 755,"
check "placeholder page belongs to the account" test "$(stat -c '%U %a' "$h/sites/lp.test/public/index.html")" = "$u 644"
check "placeholder page has its text" grep -q 'lp.test is ready' "$h/sites/lp.test/public/index.html"
check "public_html is made" test "$(readlink "$h/public_html")" = sites/lp.test/public
echo mine > "$h/sites/lp.test/public/index.html"
lib nginx "make_site_dir lp.test $u domain" >/dev/null
check "an existing site is left alone" test "$(cat "$h/sites/lp.test/public/index.html")" = mine
for p in sites sites/lp.test sites/lp.test/public; do
  plant "$victim" "$p"
  lib nginx "make_site_dir lp.test $u domain" >/dev/null 2>&1
  check "make_site_dir carries on when $p is a link" test $? = 0
  untouched "make_site_dir does not follow a linked $p"
done

# ---- PHP and LiteSpeed folders
mkdir -p "$t/php"; : > "$t/php/ini"
pool="detect; POOLD=$t/php SNIP=$t/php SOCKDIR=$t/php INIMAP=$t/php/ini; write_pool $u"
clean_home
lib php "$pool" >/dev/null 2>&1
check "tmp and logs are created" test "$(stat -c '%U %a' "$h/tmp" "$h/logs" | tr '\n' ,)" = "$u 700,$u 755,"
for p in tmp logs; do
  plant "$victim" "$p"
  lib php "$pool" >/dev/null 2>&1
  untouched "write_pool does not follow a linked $p"
done
plant "$victim" tmp
lib litespeed "home_dir $u 700 $h/tmp" >/dev/null 2>&1
untouched "LiteSpeed does not follow a linked tmp"

# ---- visitor report
printf '#!/bin/bash\nwhile [ $# -gt 0 ]; do [ "$1" = -o ] && echo report > "$2"; shift; done\n' > "$t/bin/goaccess"; chmod 755 "$t/bin/goaccess"
mkdir -p "$log"; echo '1.2.3.4 - - [01/Jan/2026:00:00:00 +0000] "GET / HTTP/1.1" 200 1 "-" "t"' > "$log/lp.test.access.log"
report() { page stats pages/report.sh PATH="$t/bin:$PATH" LP_ROW_ID=lp.test LP_DOMAINS=lp.test; }
clean_home
report >/dev/null 2>&1
check "report is saved for the account" test "$(stat -c '%U %a' "$h/stats/lp.test.html")" = "$u 600"
plant "$victim" stats; report >/dev/null 2>&1; untouched "report does not follow a linked stats folder"
plant "$victim/secret" stats/lp.test.html; report >/dev/null 2>&1; untouched "report does not follow a linked report file"

# ---- SSH keys
plant "$victim" .ssh
page sftp pages/clear.sh >/dev/null 2>&1
untouched "removing SFTP access does not follow a linked .ssh"
check "SFTP list does not read through the link" bash -c "! LP_ADDON_DIR='$t/addons/sftp' LP_DATA_DIR='$t/data' LP_USER=$u bash '$t/addons/sftp/pages/list.sh' | grep -q '\"keys\":[1-9]'"
plant "$victim/secret" .ssh/litepanel_deploy.pub
: > "$h/.ssh/litepanel_deploy"; chown "$u:$u" "$h/.ssh/litepanel_deploy"
out=$(page git pages/key.sh 2>&1)
check "the deploy key page does not read a root file" bash -c '! grep -q "root only" <<< "$1"' _ "$out"

# ---- one-click apps: the download handed to the account
clean_home; install -d -o "$u" -g "$u" -m 700 "$h/tmp"; echo payload > "$t/data/dl"; chmod 600 "$t/data/dl"
c=$(lib apps "U=$u; user_copy $t/data/dl")
check "user_copy gives the account its own copy" test "$(stat -c '%U %a' "$c") $(cat "$c")" = "$u 600 payload"
plant "$victim" tmp
lib apps "U=$u; user_copy $t/data/dl" >/dev/null 2>&1
untouched "user_copy does not follow a linked tmp"

# ---- row ids that are paths
for a in nodejs python ruby; do
  mkdir -p "$t/data/apps/$u" "$t/data/apps/other"; echo domain= > "$t/data/apps/other/web"
  for s in info delete logs deps start stop restart; do
    page "$a" "pages/$s.sh" LP_ROW_ID=../other/web >"$t/out/row" 2>&1
    rc=$?
    { [ $rc != 0 ] && grep -q 'not yours' "$t/out/row" && [ -f "$t/data/apps/other/web" ]; } || bad "$a $s refuses a path as app name"
  done
  ok "$a pages checked for path row ids"
done
mkdir -p "$t/data/workers/$u" "$t/data/workers/other"; echo folder=x > "$t/data/workers/other/queue"
for s in delete logs start stop restart; do
  page php "pages/workers-$s.sh" LP_ROW_ID=../other/queue >"$t/out/row" 2>&1
  rc=$?
  { [ $rc != 0 ] && grep -q 'not yours' "$t/out/row" && [ -f "$t/data/workers/other/queue" ]; } || bad "worker $s refuses a path as name"
done
ok "worker pages checked for path row ids"

# ---- database grants name one database, not a pattern
printf '#!/bin/bash\nprintf "%%s\\n" "$@" >> "%s/out/sql"\n' "$t" > "$t/bin/mariadb"; chmod 755 "$t/bin/mariadb"
lib apps "PATH=$t/bin:\$PATH; U=abc; new_db wp" >/dev/null 2>&1
page mariadb pages/create.sh PATH="$t/bin:$PATH" LP_USER=abc LP_INPUT_NAME=my_db >/dev/null 2>&1
check "new_db escapes _ in the grant" grep -qF 'ON `abc\_wp' "$t/out/sql"
check "database page escapes _ in the grant" grep -qF 'ON `abc\_my\_db`.*' "$t/out/sql"

[ $fails = 0 ] && echo "All passed." || echo "$fails failed."
[ $fails = 0 ]
