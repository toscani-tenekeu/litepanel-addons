# phpBB: the current release (SHA-256 from download.phpbb.com), then phpBB's command-line installer.
v=$(curl -fsSL --max-time 30 https://version.phpbb.com/phpbb/versions.json | php -r '$d=json_decode(stream_get_contents(STDIN),true); $s=$d["stable"]??[]; ksort($s); $l=end($s); echo $l["current"]??"";')
[ -n "$v" ] || fail "Could not find the latest phpBB release."
url="https://download.phpbb.com/pub/release/${v%.*}/$v/phpBB-$v.tar.bz2"
file=$(fetch_checked "$url" "$(curl -fsSL --max-time 30 "$url.sha256" | cut -d' ' -f1)" "phpbb-$v.tar.bz2") || fail "Could not download phpBB."
new_db bb
as_user tar -xjf - -C "$root" --strip-components=1 < "$file"
port=80; [ "$scheme" = https ] && port=443
cfg=$(runuser -u "$U" -- mktemp "/home/$U/tmp/phpbb.XXXXXX.yml")
runuser -u "$U" -- tee "$cfg" >/dev/null <<YML
installer:
  admin:
    name: '$auser'
    password: '$apass'
    email: '$email'
  board:
    lang: en
    name: '$(printf '%s' "$title" | sed "s/'/''/g")'
    description: '$(printf '%s' "$title" | sed "s/'/''/g")'
  database:
    dbms: mysqli
    dbhost: localhost
    dbport: ~
    dbuser: '$DB'
    dbpasswd: '$DBPASS'
    dbname: '$DB'
    table_prefix: phpbb_
  email:
    enabled: false
    smtp_delivery: false
    smtp_host: ~
    smtp_port: ~
    smtp_auth: ~
    smtp_user: ~
    smtp_pass: ~
  server:
    cookie_secure: $([ "$scheme" = https ] && echo true || echo false)
    server_protocol: $scheme://
    force_server_vars: false
    server_name: '$d'
    server_port: $port
    script_path: /
YML
out=$(php_user install/phpbbcli.php install "$cfg" 2>&1) || { as_user rm -f -- "$cfg"; fail "phpBB's installer didn't finish. $(printf '%s' "$out" | grep -v '^\s*$' | tail -4)"; }
as_user rm -f -- "$cfg"
runuser -u "$U" -- rm -rf -- "$root/install"
VERSION=$v
ADMIN_PATH="adm/"
