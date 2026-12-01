#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
u="$LP_USER"; n="${LP_INPUT_NAME:-}"; d="${LP_INPUT_DOMAIN:-}"; rt="${LP_INPUT_RUNTIME:-Node.js}"
[[ "$n" =~ ^[a-z][a-z0-9-]{0,29}$ ]] || { echo "Use lowercase letters, digits and - for the name, starting with a letter." >&2; exit 1; }
case " ${LP_DOMAINS:-} " in *" $d "*) ;; *) echo "Pick one of your domains." >&2; exit 1 ;; esac
rt=$(check_runtime "$rt") || exit 1
install -d -m 700 "$APPS/$u"
[ ! -e "$APPS/$u/$n" ] || { echo "You already have an app named $n." >&2; exit 1; }
for f in "$APPS"/*/*; do [ -f "$f" ] && [ "$(get "$f" domain)" = "$d" ] && { echo "$d already runs an app." >&2; exit 1; }; done
max="${LP_SETTING_MAX_APPS:-5}"; case "$max" in ''|*[!0-9]*) max=5 ;; esac
if [ "$max" -gt 0 ] && [ "$(apps_of "$u" | grep -c . || true)" -ge "$max" ]; then echo "Your account can have $max apps." >&2; exit 1; fi
folder="${LP_INPUT_FOLDER:-}"; folder="${folder#/}"; folder="${folder%/}"; [ -n "$folder" ] || folder="apps/$n"
[[ "$folder" =~ ^[A-Za-z0-9._/-]{1,200}$ ]] && [[ "/$folder/" != *"/../"* ]] && [[ "/$folder/" != *"/./"* ]] || { echo "Use a folder inside your home, like apps/myapp." >&2; exit 1; }
cmd="${LP_INPUT_COMMAND:-}"
ensure_runtime "$rt" >/dev/null || exit 1
port=$(free_port) || { echo "No free port for a new app." >&2; exit 1; }
dir="/home/$u/$folder"
# The folder belongs to the account; create it (and parents) as the account.
as_user "$u" mkdir -p "$dir"
if [ -z "$(ls -A "$dir")" ]; then
  if [ "$(rt_kind "$rt")" = ruby ]; then
    as_user "$u" tee "$dir/Gemfile" >/dev/null <<'GEMS'
# A starter app from litePanel. Add your gems here, then use Install dependencies.
source "https://rubygems.org"
gem "rack"
gem "puma"
GEMS
    as_user "$u" tee "$dir/config.ru" >/dev/null <<'RB'
# A starter app from litePanel. Replace it with your own (Rack, Sinatra, Rails...).
run ->(env) {
  [200, { "content-type" => "text/html; charset=utf-8" },
   ["<!doctype html><title>It works</title><h1>Your Ruby app is running</h1><p>Edit config.ru, then restart the app from litePanel.</p>"]]
}
RB
  elif [ "$(rt_kind "$rt")" = python ]; then
    as_user "$u" tee "$dir/app.py" >/dev/null <<'PY'
# A starter app from litePanel. Replace it with your own; listen on the PORT variable.
import os
from wsgiref.simple_server import make_server

def app(environ, start_response):
    start_response("200 OK", [("Content-Type", "text/html; charset=utf-8")])
    return [b"<!doctype html><title>It works</title><h1>Your Python app is running</h1><p>Edit app.py, then restart the app from litePanel.</p>"]

make_server("127.0.0.1", int(os.environ.get("PORT", "8000")), app).serve_forever()
PY
  else
    as_user "$u" tee "$dir/package.json" >/dev/null <<'JSON'
{ "name": "app", "private": true, "scripts": { "start": "node server.js" } }
JSON
    as_user "$u" tee "$dir/server.js" >/dev/null <<'JS'
// A starter app from litePanel. Replace it with your own; listen on the PORT variable.
const http = require('http')
http.createServer((req, res) => {
  res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' })
  res.end('<!doctype html><title>It works</title><h1>Your Node.js app is running</h1><p>Edit server.js, then restart the app from litePanel.</p>')
}).listen(process.env.PORT, '127.0.0.1')
JS
  fi
fi
if [ -z "$cmd" ]; then
  case "$(rt_kind "$rt")" in
    python) cmd="python app.py" ;;
    ruby) if [ -f "$dir/config.ru" ]; then cmd='bundle exec puma -b tcp://127.0.0.1:$PORT'; else cmd="ruby app.rb"; fi ;;
    *) cmd="npm start" ;;
  esac
fi
printf 'domain=%s\nruntime=%s\nfolder=%s\nport=%s\ncommand=%s\n' "$d" "$rt" "$folder" "$port" "$cmd" > "$APPS/$u/$n"
install_deps "$u" "$n" >/dev/null 2>&1 || true
write_unit "$u" "$n"
write_proxy "$d" "$port"
nginx_render "$d"
systemctl enable --now "$(unit "$u" "$n")" >/dev/null 2>&1
sleep 2
st=$(systemctl is-active "$(unit "$u" "$n")" || true)
echo "App $n is set up on $d with $rt (folder $folder, port $port)."
if [ "$st" = active ]; then echo "It is running."; else echo "It did not start yet. Open Logs to see why."; fi
