#!/bin/bash
# POST /hook/git/<token> (GitHub, GitLab, Gitea). The panel only passes the request on: this script
# finds the repository by its token, checks the signature, then queues the same deploy as "Pull now".
# Stdin: the body. Env: LP_TOKEN, LP_HOOK_SIGNATURE (GitHub), LP_HOOK_GITEA_SIGNATURE, LP_HOOK_GITLAB_TOKEN, LP_HOOK_EVENT.
. "$LP_ADDON_DIR/lib.sh"
tok="${LP_TOKEN:-}"
[[ "$tok" =~ ^[0-9a-f]{32,64}$ ]] || { echo "refused: bad token"; exit 1; }
f=""
for c in "$REG"/*__*; do
  [ -f "$c" ] && [ "$(get "$c" token)" = "$tok" ] && { f=$c; break; }
done
[ -n "$f" ] || { echo "refused: unknown token"; exit 1; }
n=$(basename "$f"); u=${n%%__*}; d=${n#*__}
id "$u" >/dev/null 2>&1 || { echo "refused: no such account"; exit 1; }
secret=$(get "$f" secret); [ -n "$secret" ] || { echo "refused: $d has no secret"; exit 1; }
body=$(mktemp); trap 'rm -f "$body"' EXIT
head -c 65536 > "$body"
# The signature is checked in constant time; the secret travels in the environment, not in a command line.
verdict=$(LP_SECRET="$secret" LP_BRANCH="$(get "$f" branch)" python3 -I -c '
import hashlib, hmac, json, os, sys
e = os.environ
body = sys.stdin.buffer.read()
secret = e["LP_SECRET"]
mac = hmac.new(secret.encode(), body, hashlib.sha256).hexdigest()
def same(a, b):
    return bool(a) and hmac.compare_digest(a.lower().encode(), b.lower().encode())
gh = e.get("LP_HOOK_SIGNATURE", "")
ok = (gh.startswith("sha256=") and same(gh[7:], mac)) or same(e.get("LP_HOOK_GITEA_SIGNATURE", ""), mac) \
    or (bool(e.get("LP_HOOK_GITLAB_TOKEN")) and hmac.compare_digest(e["LP_HOOK_GITLAB_TOKEN"].encode(), secret.encode()))
if not ok:
    print("bad signature"); sys.exit()
ev = e.get("LP_HOOK_EVENT", "").lower()
if ev == "ping":
    print("ping"); sys.exit()
if ev not in ("push", "push hook"):
    print("ignored: event " + (ev or "unknown")); sys.exit()
try:
    p = json.loads(body)
    ref = p.get("ref", "")
    gone = bool(p.get("deleted")) or set(str(p.get("after", "x"))) == {"0"}
except Exception:
    print("bad payload"); sys.exit()
want = "refs/heads/" + e["LP_BRANCH"]
if ref != want:
    print("ignored: branch " + str(ref).replace("refs/heads/", "")[:100] + " is not " + e["LP_BRANCH"])
elif gone:
    print("ignored: branch deleted")
else:
    print("deploy")
' < "$body" 2>/dev/null) || verdict="bad payload"
case "$verdict" in
  deploy) ;;
  ping) echo "$d: ping received"; exit 0 ;;
  "bad signature"|"bad payload") echo "refused: $verdict for $d"; exit 1 ;;
  *) echo "$d: $verdict"; exit 0 ;;
esac
q="$LOGS/${u}__$d.queued"
if start_deploy "$u" "$d" 2>/dev/null; then
  echo "$d: deploy started"
else
  # One is running: ask for another round when it ends (deploy.sh), unless it already ended meanwhile.
  install -d -m 700 "$LOGS"; : > "$q"
  if systemctl is-active -q "$(deploy_unit "$u" "$d")"; then
    echo "$d: a deploy is running; another is queued"
  elif [ -f "$q" ]; then
    rm -f "$q"; start_deploy "$u" "$d" 2>/dev/null && echo "$d: deploy started" || echo "$d: could not start the deploy"
  fi
fi
exit 0
