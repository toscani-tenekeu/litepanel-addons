# Shared by the apps addon scripts.
set -euo pipefail
# Steps run as the account's user must not start in the root-only addon folder.
cd /
REG="$LP_DATA_DIR/installs"   # installs/<user>__<domain> holds key=value lines
CACHE="$LP_DATA_DIR/cache"
genpass() { head -c 96 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | cut -c1-${1:-20}; }
reg_file() { echo "$REG/${1}__${2}"; }
get() { sed -n "s/^$2=//p" "$1" | head -1; }

# The one-click apps and their installer files.
APPS_LIST="WordPress Joomla Nextcloud phpBB Grav"
slug() { echo "$1" | tr 'A-Z' 'a-z'; }

as_user() { runuser -u "$U" -- env HOME="/home/$U" "$@"; }
# PHP as the account, started in the website folder ($root).
php_user() { as_user env --chdir="$root" php -d memory_limit=1024M -d max_execution_time=0 "$@"; }

# A database named like the account's others (<user>_<prefix><hex>), so it shows on the Databases page.
new_db() { # prefix  -> sets DB and DBPASS
  DB="${U}_$1$(head -c 4 /dev/urandom | od -An -tx1 | tr -d ' \n')"
  DBPASS=$(genpass 24)
  mariadb -e "CREATE DATABASE \`$DB\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci; CREATE USER '$DB'@'localhost' IDENTIFIED BY '$DBPASS'; GRANT ALL PRIVILEGES ON \`${DB//_/\\_}\`.* TO '$DB'@'localhost';"
}
drop_db() { # name
  [[ "$1" =~ ^${U}_[a-z]+[0-9a-f]{8}$ ]] || return 0
  mariadb -e "DROP DATABASE IF EXISTS \`$1\`; DROP USER IF EXISTS '$1'@'localhost';"
}

# Downloads a file once a day into the cache, checked against a checksum (sha1, sha256 or sha512).
fetch_checked() { # url checksum name  -> prints the cached path
  local url=$1 want=$2 name=$3 f got
  install -d -m 700 "$CACHE"
  f="$CACHE/$name"
  if [ ! -s "$f" ] || [ -n "$(find "$f" -mmin +1440)" ]; then
    curl -fsSL --proto =https --max-time 600 -o "$f.part" "$url"
    case ${#want} in
      40) got=$(sha1sum "$f.part" | cut -d' ' -f1) ;;
      64) got=$(sha256sum "$f.part" | cut -d' ' -f1) ;;
      128) got=$(sha512sum "$f.part" | cut -d' ' -f1) ;;
      *) got=x ;;
    esac
    if [ "$got" != "$want" ]; then rm -f -- "$f.part"; echo "The $name download didn't match its checksum. Try again." >&2; return 1; fi
    mv -f "$f.part" "$f"
  fi
  echo "$f"
}

# The latest GitHub release asset whose name matches, with the SHA-256 GitHub publishes for it.
gh_asset() { # repo regex  -> prints "url sha256"
  curl -fsSL --max-time 30 "https://api.github.com/repos/$1/releases/latest" | php -r '
    $d = json_decode(stream_get_contents(STDIN), true); $re = $argv[1];
    foreach ($d["assets"] ?? [] as $a) {
      if (preg_match("/$re/", $a["name"])) { echo $a["browser_download_url"], " ", preg_replace("/^sha256:/", "", $a["digest"] ?? ""), "\n"; exit; }
    }' "$2"
}

# A root-only cached download, copied where the account can read it. Prints the copy's path.
user_copy() { # file
  # One step as the account: it creates the file and writes it, root only supplies the content.
  runuser -u "$U" -- sh -c 'cd / && f=$(mktemp "$1/dl.XXXXXX") && cat > "$f" && echo "$f"' sh "/home/$U/tmp" < "$1"
}

# True when the account is at its disk limit.
over_quota() {
  command -v quota >/dev/null 2>&1 || return 1
  quota -w -u "$U" 2>/dev/null | awk 'NR > 2 && $2 ~ /\*$/ {found = 1} END {exit !found}'
}

site_scheme() { if [ -f "/etc/nginx/litepanel/ssl/$1.conf" ]; then echo https; else echo http; fi; }

# Runs a request through this server's nginx, for web installers.
local_curl() { # domain path [curl args...]
  local d=$1 p=$2 s port; shift 2
  s=$(site_scheme "$d"); port=80; [ "$s" = https ] && port=443
  curl -sk --max-time 120 --resolve "$d:$port:127.0.0.1" "$s://$d$p" "$@"
}
