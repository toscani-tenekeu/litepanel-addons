# Shared by the Python app scripts.
set -euo pipefail
cd /
LANG_TITLE="Python apps"
RT_PREFIX="Python"
. "$LP_ADDON_DIR/apps.sh"
PY_ROOT=/opt/litepanel/python

py_versions() { local v="${LP_SETTING_PYTHON_VERSIONS:-3.13 3.14 3.12}"; echo "$v" | tr -cs '0-9.' ' '; }
default_py() { set -- $(py_versions); echo "${1:-3.13}"; }

# "Python 3.12" -> 3.12; the old value "Python" is the system Python.
rt_ver() { case "$1" in "Python "*) echo "${1#Python }" ;; *) echo system ;; esac; }
rt_name() { if [ "$1" = system ]; then echo "Python"; else echo "Python $1"; fi; }
# Checks a choice against the versions the admin offers. Prints the normalised runtime.
check_runtime() { # "Python 3.12"
  local v; v=$(rt_ver "$1")
  [ "$v" = system ] && { echo "Python"; return 0; }
  case " $(py_versions) " in *" $v "*) echo "Python $v" ;; *) echo "Python $v is not offered on this server. Choose one of: $(py_versions)" >&2; return 1 ;; esac
}
# Installs what the runtime needs, the first time an app uses it.
ensure_runtime() { local v; v=$(rt_ver "$1"); [ "$v" = system ] || install_python "$v"; }
python_bin() { local v; v=$(rt_ver "$1"); if [ "$v" = system ]; then echo python3; else echo "$PY_ROOT/$v/bin/python3"; fi; }
# PATH for an app of this runtime (its virtual environment first).
app_path() { echo "$2/.venv/bin:/usr/local/bin:/usr/bin:/bin"; } # runtime folder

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
  sync_path
}

list_runtime() { if [ "$1" = "Python" ]; then echo "Python $(python3 -c 'import sys; print("%d.%d" % sys.version_info[:2])') (system)"; else echo "$1"; fi; }
unit_env() { echo "Environment=PYTHONUNBUFFERED=1"; }
unit_env_args() { echo "-E PYTHONUNBUFFERED=1"; }

# Shell lines that install the app's packages in its virtual environment (run as the account in its folder).
deps_steps() { # user name
  local f="$APPS/$1/$2" dir cmd py
  dir="/home/$1/$(get "$f" folder)"; cmd=$(get "$f" command); py=$(python_bin "$(get "$f" runtime)")
  echo "[ -x .venv/bin/python ] || $py -m venv .venv"
  as_user "$1" test -f "$dir/requirements.txt" && echo ".venv/bin/pip install -q -r requirements.txt"
  # The server the start command names, when requirements.txt does not bring it.
  case "$cmd" in
    gunicorn*) echo ".venv/bin/python -c 'import gunicorn' 2>/dev/null || .venv/bin/pip install -q gunicorn" ;;
    uvicorn*) echo ".venv/bin/python -c 'import uvicorn' 2>/dev/null || .venv/bin/pip install -q uvicorn" ;;
  esac
  return 0
}

# Django: gunicorn <project>.wsgi, migrate (+ collectstatic and the static folder from STATIC_ROOT);
# Flask: gunicorn <module>:<app>; FastAPI: uvicorn <module>:<app>.
detect_app() { # user (in the app folder)
  as_user "$1" python3 -I -c '
import glob, os, re
start = build = static = ""
bind = "-b 127.0.0.1:$PORT"
if os.path.isfile("manage.py"):
    for w in sorted(glob.glob("*/wsgi.py")):
        if "get_wsgi_application" in open(w, errors="ignore").read():
            start = "gunicorn " + w.split("/")[0] + ".wsgi " + bind
            build = "python manage.py migrate --noinput"
            s = open(os.path.join(os.path.dirname(w), "settings.py"), errors="ignore").read() if os.path.isfile(os.path.join(os.path.dirname(w), "settings.py")) else ""
            m = re.search(r"^STATIC_ROOT\s*=.*?[\x27\"]([A-Za-z0-9_./-]+)[\x27\"]", s, re.M)
            if m:
                build += " && python manage.py collectstatic --noinput"
                static = m.group(1).strip("/").split("/")[-1]
            break
if not start:
    for f in ["app.py", "wsgi.py", "main.py", "application.py", "server.py"]:
        if not os.path.isfile(f):
            continue
        src = open(f, errors="ignore").read(); mod = f[:-3]
        m = re.search(r"^(\w+)\s*=\s*(Flask|FastAPI)\(", src, re.M)
        if m and m.group(2) == "FastAPI":
            start = "uvicorn %s:%s --host 127.0.0.1 --port $PORT" % (mod, m.group(1)); break
        if m:
            start = "gunicorn %s:%s %s" % (mod, m.group(1), bind); break
        if re.search(r"^def create_app\(", src, re.M):
            start = "gunicorn \x27%s:create_app()\x27 %s" % (mod, bind); break
print(start + "\x1f" + build + "\x1f" + static)
' 2>/dev/null
}

write_starter() { # user dir
as_user "$1" tee "$2/app.py" >/dev/null <<'PY'
# A starter app from litePanel. Replace it with your own; listen on the PORT variable.
import os
from wsgiref.simple_server import make_server

def app(environ, start_response):
    start_response("200 OK", [("Content-Type", "text/html; charset=utf-8")])
    return [b"<!doctype html><title>It works</title><h1>Your Python app is running</h1><p>Edit app.py, then restart the app from litePanel.</p>"]

make_server("127.0.0.1", int(os.environ.get("PORT", "8000")), app).serve_forever()
PY
}
default_command() { echo "python app.py"; }
# A virtual environment is tied to one Python.
reset_packages() { as_user "$1" rm -rf -- "${2:?}/.venv"; }
